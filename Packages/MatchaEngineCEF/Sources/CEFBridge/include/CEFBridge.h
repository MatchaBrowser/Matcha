// What Swift sees of CEF: Objective-C types without any of CEF's own, so that only CEFBridge compiles CEF's headers.
#import <AppKit/AppKit.h>

NS_ASSUME_NONNULL_BEGIN

/// The app's NSApplication in the Chromium version (its Info.plist's principal class): CEF must know when the app is
/// sending an event.
@interface MatchaCEFApplication : NSApplication
@end

/// CEF in the app's process: started once, before the first page, and shut down when the app quits.
@interface MCEFRuntime : NSObject
/// Loads the framework from the app's bundle and starts CEF, its data under `rootCachePath`; NO if the framework is
/// missing or CEF refused to start (another process uses the same folder, say).
/// `languages`: what websites are told, by preference (“fr-FR,fr,en”).
+ (BOOL)startWithRootCachePath:(NSString *)rootCachePath
                          locale:(nullable NSString *)locale
                       languages:(NSString *)languages;
@property(class, readonly) BOOL isRunning;
/// Closes the pages left, waits for them (three seconds at most), then stops CEF; nothing if it isn't running.
+ (void)shutdown;
@end

/// What a page reports, on the main thread.
@protocol MCEFBrowserDelegate <NSObject>
- (void)browserAddressDidChange:(nullable NSString *)address;
- (void)browserTitleDidChange:(nullable NSString *)title;
- (void)browserLoadingDidChange:(BOOL)isLoading canGoBack:(BOOL)canGoBack canGoForward:(BOOL)canGoForward;
- (void)browserProgressDidChange:(double)progress;
/// A new document of the main frame starts (`url`): the previous one is gone.
- (void)browserDidCommit:(NSString *)url;
/// The page started or stopped using the camera or the microphone.
- (void)browserMediaAccessDidChange:(BOOL)isCapturing;
/// CEF made the browser, which loads nothing before `startLoading`: the app's scripts are installed first.
- (void)browserDidStart;
/// An event of the DevTools protocol about the app's scripts (`Runtime.bindingCalled`), the page's documents (`Page.…`) or
/// the frames living in other processes (`Target.…`); `parameters` is JSON, `session` the frame's (empty: the page's own
/// process).
- (void)browserDevToolsEvent:(NSString *)method parameters:(NSData *)parameters session:(NSString *)session;
@end

/// A frame of the page, as CEF knows it when it asks something.
NS_SWIFT_SENDABLE
@interface MCEFFrameInfo : NSObject
@property(nonatomic, readonly) BOOL isMainFrame;
/// Address of its document; nil if unknown.
@property(nonatomic, readonly, nullable) NSString *url;
/// CEF's identifier of the frame.
@property(nonatomic, readonly) NSString *identifier;
- (instancetype)initWithMain:(BOOL)isMainFrame url:(nullable NSString *)url identifier:(NSString *)identifier;
@end

/// What starts a navigation.
typedef NS_ENUM(NSInteger, MCEFTransition) {
  MCEFTransitionLink,
  MCEFTransitionForm,
  MCEFTransitionBackForward,
  MCEFTransitionReload,
  MCEFTransitionOther,
};

/// Keys held for a navigation that opens elsewhere, as Chromium reports them (its window disposition).
typedef NS_OPTIONS(NSInteger, MCEFModifiers) {
  MCEFModifierShift = 1 << 0,
  MCEFModifierCommand = 1 << 3,
  MCEFModifierOption = 1 << 2,
};

/// A navigation about to start, or a window about to open.
NS_SWIFT_SENDABLE
@interface MCEFNavigationRequest : NSObject
@property(nonatomic, readonly) NSString *url;
/// The frame to navigate, or the one asking for a window.
@property(nonatomic, readonly) MCEFFrameInfo *frame;
@property(nonatomic, readonly) MCEFTransition transition;
@property(nonatomic, readonly) MCEFModifiers modifiers;
@property(nonatomic, readonly) BOOL userGesture;
/// For a new window: its size, when the page gives one (0: none).
@property(nonatomic, readonly) double width;
@property(nonatomic, readonly) double height;
- (instancetype)initWithURL:(NSString *)url
                      frame:(MCEFFrameInfo *)frame
                 transition:(MCEFTransition)transition
                  modifiers:(MCEFModifiers)modifiers
                userGesture:(BOOL)userGesture
                      width:(double)width
                     height:(double)height;
@end

/// A download, as CEF reports it.
NS_SWIFT_SENDABLE
@interface MCEFDownloadItem : NSObject
@property(nonatomic, readonly) uint32_t identifier;
@property(nonatomic, readonly) NSString *url;
@property(nonatomic, readonly, nullable) NSString *mimeType;
@property(nonatomic, readonly) NSString *suggestedName;
@property(nonatomic, readonly) int64_t receivedBytes;
/// -1 when unknown.
@property(nonatomic, readonly) int64_t totalBytes;
@property(nonatomic, readonly) BOOL isComplete;
@property(nonatomic, readonly) BOOL isCanceled;
@property(nonatomic, readonly) BOOL isInterrupted;
- (instancetype)initWithIdentifier:(uint32_t)identifier
                               url:(NSString *)url
                          mimeType:(nullable NSString *)mimeType
                     suggestedName:(NSString *)suggestedName
                          received:(int64_t)received
                             total:(int64_t)total
                          complete:(BOOL)complete
                          canceled:(BOOL)canceled
                       interrupted:(BOOL)interrupted;
@end

@class MCEFBrowserView;

/// What a page asks of the app, on the main thread: answered at once (navigation, window) or later (completion).
@protocol MCEFBrowserEvents <NSObject>
/// A navigation of `request.frame` (or a new window's, `request.modifiers` set) is about to start; NO cancels it.
- (BOOL)browserShouldNavigate:(MCEFNavigationRequest *)request;
/// The page asks for a window: the view of the new page (`MCEFBrowserView.popupView`), or nil to refuse it.
- (nullable MCEFBrowserView *)browserViewForWindow:(MCEFNavigationRequest *)request;
/// `window.close()`.
- (void)browserRequestsClose;
/// `alert` (0), `confirm` (1), `prompt` (2) of the frame of `originURL`.
- (void)browserShowsDialog:(NSInteger)kind
                   message:(NSString *)message
               defaultText:(NSString *)defaultText
                    origin:(nullable NSString *)originURL
                completion:(void (^)(BOOL confirmed, NSString *_Nullable text))completion;
/// Files for an `<input type="file">`; nil: none.
- (void)browserChoosesFilesMultiple:(BOOL)multiple
                        directories:(BOOL)directories
                         completion:(void (^)(NSArray<NSString *> *_Nullable paths))completion;
/// A server (or a proxy) asks for a user name and password; nil: cancel.
- (void)browserNeedsCredentialForHost:(NSString *)host
                                 port:(int)port
                                realm:(nullable NSString *)realm
                               scheme:(NSString *)scheme
                              isProxy:(BOOL)isProxy
                           completion:(void (^)(NSString *_Nullable user, NSString *_Nullable password))completion;
/// The certificate of `url` isn't trusted (`code`: Chromium's error); YES goes on anyway.
- (void)browserCertificateError:(int)code
                            url:(NSString *)url
                          chain:(NSArray<NSData *> *)chain
                     completion:(void (^)(BOOL proceed))completion;
/// Camera, microphone for `frame`.
- (void)browserRequestsCamera:(BOOL)camera
                   microphone:(BOOL)microphone
                        frame:(MCEFFrameInfo *)frame
                   completion:(void (^)(BOOL allowed))completion;
/// A load failed (`code`: Chromium's network error).
- (void)browserLoadFailed:(int)code url:(NSString *)url isMainFrame:(BOOL)isMainFrame;
/// The page's process ended.
- (void)browserProcessTerminated;
/// A download is about to start: where to write it, or nil to cancel it.
/// `approved`: the app turned a navigation into this download already.
- (void)browserDownloadWillStart:(MCEFDownloadItem *)item
                        approved:(BOOL)approved
                      completion:(void (^)(NSString *_Nullable path))completion;
- (void)browserDownloadDidUpdate:(MCEFDownloadItem *)item;
@end

/// A file of a page of the app's own.
NS_SWIFT_SENDABLE
@interface MCEFResource : NSObject
@property(nonatomic, readonly) NSData *data;
@property(nonatomic, readonly) NSDictionary<NSString *, NSString *> *headers;
- (instancetype)initWithData:(NSData *)data headers:(NSDictionary<NSString *, NSString *> *)headers;
@end

/// A request of the page, asked to the blocker.
NS_SWIFT_SENDABLE
@interface MCEFRequest : NSObject
@property(nonatomic, readonly) NSString *url;
/// The page's main document, whichever frame asks.
@property(nonatomic, readonly) NSString *documentURL;
/// What it loads: "document", "script", "style-sheet", "image", "font", "media", "fetch", "ping" or "other".
@property(nonatomic, readonly) NSString *kind;
@property(nonatomic, readonly) BOOL isInMainFrame;
- (instancetype)initWithURL:(NSString *)url documentURL:(NSString *)documentURL kind:(NSString *)kind inMainFrame:(BOOL)inMainFrame;
@end

/// Whether a request must be blocked.
typedef BOOL (^NS_SWIFT_SENDABLE MCEFRequestFilter)(MCEFRequest *request);

/// The security of the displayed document's connection.
NS_SWIFT_SENDABLE
@interface MCEFSecurity : NSObject
@property(nonatomic, readonly) BOOL isSecureConnection;
/// Something of the page (image, script, form) came without encryption.
@property(nonatomic, readonly) BOOL hasInsecureContent;
/// The server's certificate then its issuers, DER encoded; empty without a certificate.
@property(nonatomic, readonly) NSArray<NSData *> *certificateChain;
- (instancetype)initWithSecure:(BOOL)secure insecureContent:(BOOL)insecure chain:(NSArray<NSData *> *)chain;
@end

/// The website data of a profile (cookies, storage, cache): pages made with the same one share them.
@interface MCEFContext : NSObject
/// `cachePath`: the profile's folder, right under the runtime's (CEF keeps the data of any other in memory); nil keeps
/// everything in memory.
- (instancetype)initWithCachePath:(nullable NSString *)cachePath NS_DESIGNATED_INITIALIZER;
- (instancetype)init NS_UNAVAILABLE;
/// The app quits: CEF stops only once nothing holds its objects.
+ (void)releaseAll;
@end

/// A page: a CEF browser filling this view. The browser exists once CEF made it: what is asked before is done then.
@interface MCEFBrowserView : NSView
/// For a page of the app's own: what answers every request of the page (nil fails it), on the main thread; nothing
/// reaches the network. Set before the first load.
@property(nonatomic, copy, nullable) MCEFResource *_Nullable (^resourceProvider)(NSString *url);
/// The blocker: asked about every request of the page but its main document, on a thread of CEF's; nil blocks nothing.
@property(nonatomic, copy, nullable) MCEFRequestFilter requestFilter;
@property(nonatomic, weak, nullable) id<MCEFBrowserDelegate> delegate;
@property(nonatomic, weak, nullable) id<MCEFBrowserEvents> events;
- (instancetype)initWithFrame:(NSRect)frame;
/// `context`: the page's profile, nil for the engine's own. `createsBrowser`: NO for a view whose browser CEF makes for a
/// window (`popupView`), in its opener's profile.
- (instancetype)initWithFrame:(NSRect)frame
                      context:(nullable MCEFContext *)context
               createsBrowser:(BOOL)createsBrowser NS_DESIGNATED_INITIALIZER;
/// A view whose browser CEF makes for a window a page asked for (`browserViewForWindow:`).
+ (instancetype)popupView;
- (nullable instancetype)initWithCoder:(NSCoder *)coder NS_UNAVAILABLE;
- (void)loadURL:(NSString *)url;
- (void)goBack;
- (void)goForward;
- (void)reload;
- (void)reloadIgnoringCache;
- (void)stopLoading;
/// Zoom of the page (1 = 100%).
@property(nonatomic) double zoomFactor;
/// Closes the browser for good; the view shows nothing after.
- (void)close;

/// The displayed entry of the history: its address and its connection's security; nil before the first document.
@property(nonatomic, readonly, nullable) NSString *displayedEntryURL;
@property(nonatomic, readonly, nullable) MCEFSecurity *displayedEntrySecurity;
/// The back/forward history's addresses, oldest first, and the index of the displayed one (-1: none).
- (NSArray<NSString *> *)historyURLsWithCurrentIndex:(NSInteger *)currentIndex;
/// Finds `text` (case insensitive, from the current match); `completion` says whether there is a match.
- (void)findText:(NSString *)text backwards:(BOOL)backwards completion:(void (^)(BOOL found))completion;
/// Ends the find and deselects its match.
- (void)stopFinding;
@property(nonatomic) BOOL audioMuted;
/// Loads `url` in the main frame without asking the events again (they allowed it after CEF had asked).
- (void)allowNavigationLater:(NSString *)url;
/// Downloads `url` (a navigation the app turned into a download).
- (void)startDownload:(NSString *)url;
- (void)cancelDownload:(uint32_t)identifier;
/// Runs a method of the DevTools protocol on the page, or on a frame living in another process (`session`, given by
/// `Target.attachedToTarget`); `completion` gets its result, or nil if it failed or the frame went away.
- (void)runDevToolsMethod:(NSString *)method
               parameters:(nullable NSDictionary<NSString *, id> *)parameters
                  session:(nullable NSString *)session
               completion:(void (^)(NSDictionary<NSString *, id> *_Nullable result))completion;
/// The delegate is done with `browserDidStart`: the address asked meanwhile loads.
- (void)startLoading;
@end

NS_ASSUME_NONNULL_END
