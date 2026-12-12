# Flags Swift files that use a framework without importing it (Xcode errors like "has no member ..."). Run from ios/: python3 ../tools/check_imports.py
import re,sys,glob
rules={
 'Photos':r'\bPH(Asset|PhotoLibrary|Fetch|ImageManager|ImageRequest|VideoRequest|AuthorizationStatus|AccessLevel|AssetChangeRequest|AssetResource|Change|ContentEditing|LivePhoto)\w*',
 'PhotosUI':r'presentLimitedLibraryPicker|PhotosPicker|PHPicker\w*|PHLivePhotoView',
 'AVFoundation':r'\bAV(Asset|URLAsset|Player\b|PlayerItem|AssetExport|AssetImageGenerator|MediaType|FileType|AssetWriter|AssetReader|VideoComposition)\w*',
 'AVKit':r'\bVideoPlayer\b|AVPlayerViewController',
 'Vision':r'\bVN[A-Z]\w*',
 'CoreImage':r'\bCI(Image|Filter|Context|Vector)\b|CIFilter\.',
 'StoreKit':r'\bProduct\b|(?<!SwiftUI\.)\bTransaction\b|\bAppStore\b|manageSubscriptionsSheet|refundRequestSheet|offerCodeRedemption|VerificationResult|SubscriptionStoreView|requestReview',
 'WidgetKit':r'\bWidgetCenter\b|\bTimelineProvider\b|\bWidgetConfiguration\b',
 'ActivityKit':r'\bActivity(Attributes|Content|Configuration|AuthorizationInfo|UIDismissalPolicy)\b|\bActivity<|\bDynamicIsland\b',
 'AppIntents':r'\bAppIntent\b|AppShortcut|IntentResult|Button\(intent:|Toggle\(isOn:[^)]*intent:',
 'UIKit':r'\bUI(Application|Image\b|Color|Window|ViewController|View\b|TraitCollection|ImpactFeedback|NotificationFeedback|SelectionFeedback|Device|Screen|UserInterfaceStyle|GraphicsImageRenderer|Font)\w*',
 'XCTest':r'\bXCTest\w*|XCTAssert',
 'StoreKitTest':r'\bSKTestSession\b',
 'Observation':r'@Observable\b',
 'SwiftUI':r'\bsome View\b|@State\b|@Environment\(',
}
implied={'AVKit':{'AVFoundation'},'SwiftUI':{'UIKit','Foundation','Observation'},'UIKit':{'Foundation'},'CoreImage.CIFilterBuiltins':{'CoreImage'},'StoreKitTest':{'StoreKit'},'PhotosUI':{'Photos'}}
bad=0
for f in sorted(glob.glob('**/*.swift',recursive=True)):
    if '.build' in f: continue
    src=open(f).read()
    code=re.sub(r'//.*','',src)
    imps=set(re.findall(r'^\s*(?:@testable\s+|@preconcurrency\s+)?import\s+([\w.]+)',src,re.M))
    have=set(imps)
    for i in list(imps): have|=implied.get(i,set())
    for mod,pat in rules.items():
        m=re.search(pat,code)
        if m and mod not in have:
            bad+=1; print(f"{f}: uses {m.group(0)!r} but no import {mod} (imports: {sorted(imps)})")
print('issues',bad)
