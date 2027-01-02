// IL ROBOT DEL TOCCO (26 dic): appoggia dita vere sul simulatore di Apple. Solo ramo claude/tocco, non entra mai nell'app.
// L'app (RegistaTocco.swift) scrive i comandi in /tmp/tocco: cmd-N.json; qui si eseguono e si risponde ok-N.txt.
#import <XCTest/XCTest.h>
#import <QuartzCore/QuartzCore.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>

@interface NSObject (DitaFinte)
- (instancetype)initForTouchAtPoint:(CGPoint)p offset:(NSTimeInterval)o;
- (void)moveToPoint:(CGPoint)p atOffset:(NSTimeInterval)o;
- (void)liftUpAtOffset:(NSTimeInterval)o;
- (instancetype)initWithName:(NSString *)n interfaceOrientation:(long long)o;
- (void)addPointerEventPath:(id)p;
- (BOOL)synthesizeWithError:(NSError **)e;
- (id)eventSynthesizer;
- (id)synthesizeEvent:(id)e completion:(void (^)(BOOL, NSError *))c;
@end

@interface DitoRobot : XCTestCase
@end

static NSString *const kCartella = @"/tmp/tocco";
static FILE *gRegistro = NULL;

static void segna(NSString *s) {
    if (gRegistro) { fprintf(gRegistro, "%.3f %s\n", CACurrentMediaTime(), s.UTF8String); fflush(gRegistro); }
}

@implementation DitoRobot {
    XCUIApplication *_app;
    XCUIApplication *_molla;                 // SpringBoard: gli avvisi di iOS
    int _strada;                             // 0: synthesizeWithError, 1: eventSynthesizer
    CGPoint _mouse;                          // dov'è rimasto il puntatore
    BOOL _mouseRaccontato;
}

/// XCTest aspetta che l'app stia ferma prima e dopo ogni gesto: qui l'app si muove sempre, e non si aspetta mai.
static int neutralizza(void) {
    int fatti = 0;
    unsigned n = 0;
    Class *tutte = objc_copyClassList(&n);
    for (unsigned i = 0; i < n; i++) {
        const char *nome = class_getName(tutte[i]);
        if (strncmp(nome, "XC", 2) != 0) continue;
        unsigned m = 0;
        Method *metodi = class_copyMethodList(tutte[i], &m);
        for (unsigned j = 0; j < m; j++) {
            NSString *s = NSStringFromSelector(method_getName(metodi[j]));
            if ([s rangeOfString:@"waitForQuiescence" options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
            const char *tipo = method_getTypeEncoding(metodi[j]);
            char r = tipo ? tipo[0] : '?';
            IMP nuova = NULL;
            if (r == 'v') nuova = imp_implementationWithBlock(^(id io) { });
            else if (r == 'B' || r == 'c') nuova = imp_implementationWithBlock(^BOOL(id io) { return YES; });
            if (nuova) { method_setImplementation(metodi[j], nuova); fatti++; }
            segna([NSString stringWithFormat:@"%s %s %@ %s", nuova ? "neutro" : "lasciato", nome, s, tipo ?: ""]);
        }
        free(metodi);
    }
    free(tutte);
    return fatti;
}

- (void)setUp {
    self.continueAfterFailure = YES;
    [NSFileManager.defaultManager createDirectoryAtPath:kCartella withIntermediateDirectories:YES attributes:nil error:nil];
    gRegistro = fopen([kCartella stringByAppendingPathComponent:@"robot.log"].fileSystemRepresentation, "a");
}

- (NSString *)gesto:(NSArray *)dita {
    Class strada = NSClassFromString(@"XCPointerEventPath"), registro = NSClassFromString(@"XCSynthesizedEventRecord");
    if (!strada || !registro) return @"errore: XCTest senza dita finte";
    id r = [[registro alloc] initWithName:@"dito" interfaceOrientation:1];
    for (NSArray *punti in dita) {
        NSArray *a = punti.firstObject;
        id s = [[strada alloc] initForTouchAtPoint:CGPointMake([a[1] doubleValue], [a[2] doubleValue]) offset:[a[0] doubleValue]];
        double x = [a[1] doubleValue], y = [a[2] doubleValue], t = [a[0] doubleValue];
        for (NSUInteger i = 1; i < punti.count; i++) {
            NSArray *q = punti[i];
            double t1 = [q[0] doubleValue], x1 = [q[1] doubleValue], y1 = [q[2] doubleValue];
            if (x1 != x || y1 != y) [s moveToPoint:CGPointMake(x1, y1) atOffset:t1];
            t = t1; x = x1; y = y1;
        }
        [s liftUpAtOffset:t];
        [r addPointerEventPath:s];
    }
    return [self manda:r];
}

/// Il puntatore (iPad col mouse, come sul Mac): da dov'era al punto nuovo in un terzo di secondo, senza premere. «hover» di XCTest sul simulatore non arriva.
- (NSString *)puntatore:(CGPoint)b {
    Class strada = NSClassFromString(@"XCPointerEventPath"), registro = NSClassFromString(@"XCSynthesizedEventRecord");
    SEL mouse = NSSelectorFromString(@"initForMouseEventsAtLocation:"), muovi = NSSelectorFromString(@"moveMouseToPoint:atOffset:duration:");
    long o = 1;
    @try { o = [[_app valueForKey:@"interfaceOrientation"] longValue]; } @catch (NSException *e) { segna([NSString stringWithFormat:@"orientamento non letto: %@", e.reason]); }
    BOOL puo = [strada instancesRespondToSelector:mouse] && [strada instancesRespondToSelector:muovi];
    if (!_mouseRaccontato) {
        _mouseRaccontato = YES;
        id ha = @"non si sa"; @try { ha = [XCUIDevice.sharedDevice valueForKey:@"supportsPointerInteraction"]; } @catch (NSException *e) { }
        segna([NSString stringWithFormat:@"puntatore: il dispositivo lo ha? %@ · strada del mouse %d · orientamento %ld", ha, puo, o]);
        unsigned m = 0; Method *v = class_copyMethodList(strada, &m);
        NSMutableArray *nomi = NSMutableArray.array;
        for (unsigned i = 0; i < m; i++) [nomi addObject:NSStringFromSelector(method_getName(v[i]))];
        free(v);
        segna([@"strade: " stringByAppendingString:[[nomi sortedArrayUsingSelector:@selector(compare:)] componentsJoinedByString:@" "]]);
    }
    if (!puo) return @"errore: niente strada del mouse";
    CGPoint a = _mouse;
    id s = ((id (*)(id, SEL, CGPoint))objc_msgSend)([strada alloc], mouse, a);
    ((void (*)(id, SEL, CGPoint, double, double))objc_msgSend)(s, muovi, b, 0.05, 0.35);
    id r = [[registro alloc] initWithName:@"puntatore" interfaceOrientation:o];
    [r addPointerEventPath:s];
    _mouse = b;
    return [self manda:r];
}

- (NSString *)manda:(id)r {
    __block NSError *errore = nil;
    __block BOOL ok = NO;
    if (_strada == 0) {
        @try { ok = [r synthesizeWithError:&errore]; }
        @catch (NSException *e) { errore = [NSError errorWithDomain:@"dito" code:1 userInfo:@{NSLocalizedDescriptionKey: e.reason ?: @"eccezione"}]; }
        if (ok) return @"fatto";
        segna([NSString stringWithFormat:@"synthesizeWithError non va: %@", errore]);
        _strada = 1;
    }
    id sint = [XCUIDevice.sharedDevice eventSynthesizer];
    dispatch_semaphore_t s = dispatch_semaphore_create(0);
    [sint synthesizeEvent:r completion:^(BOOL si, NSError *e) { ok = si; errore = e; dispatch_semaphore_signal(s); }];
    NSDate *fine = [NSDate dateWithTimeIntervalSinceNow:12];
    while (dispatch_semaphore_wait(s, DISPATCH_TIME_NOW) != 0 && fine.timeIntervalSinceNow > 0) [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:0.002]];
    return ok ? @"fatto" : [NSString stringWithFormat:@"errore: %@", errore];
}

static void tastiDi(id<XCUIElementSnapshot> n, NSMutableArray *v) {
    if (n.elementType == XCUIElementTypeButton && n.frame.size.width > 1) [v addObject:n];
    for (id<XCUIElementSnapshot> c in n.children) tastiDi(c, v);
}

/// Gli avvisi di iOS (notifiche, posizione, fotocamera…): si accettano, uno dopo l'altro. I tasti si leggono da una fotografia dell'avviso: su iOS 27
/// ognuno ne ha un altro uguale dentro, e a chiederli per nome XCTest si ferma (29 dic: il robot è rimasto un'ora ad aspettare).
- (NSString *)avvisi {
    NSArray *si = @[@"Consenti", @"Allow", @"Consenti durante l’uso dell’app", @"Allow While Using App", @"Consenti accesso completo", @"Allow Full Access",
                    @"OK", @"Ok", @"Consenti a tutte", @"Continua", @"Continue", @"Non ora", @"Not Now"];
    int fatti = 0;
    for (int giro = 0; giro < 8; giro++) {
        @try {
            XCUIElement *avviso = _molla.alerts.firstMatch;
            if (![avviso waitForExistenceWithTimeout:giro == 0 ? 1.5 : 0.8]) break;
            NSError *e = nil;
            id<XCUIElementSnapshot> s = [avviso snapshotWithError:&e], scelto = nil;
            NSMutableArray *v = NSMutableArray.array;
            if (s) tastiDi(s, v);
            for (NSString *n in si) { for (id<XCUIElementSnapshot> b in v) if ([b.label isEqualToString:n]) { scelto = b; break; } if (scelto) break; }
            if (!scelto) for (id<XCUIElementSnapshot> b in v) if ([b.identifier containsString:@"-allow-"]) { scelto = b; break; }
            if (!scelto) scelto = v.count > 1 ? v[1] : v.firstObject;
            if (!scelto) { segna([NSString stringWithFormat:@"avviso senza tasti: %@", e]); [NSThread sleepForTimeInterval:0.5]; continue; }
            CGRect f = scelto.frame;
            segna([NSString stringWithFormat:@"avviso «%@» → %@ in %.0f,%.0f", s.label, scelto.label, CGRectGetMidX(f), CGRectGetMidY(f)]);
            [self gesto:@[@[@[@0, @(CGRectGetMidX(f)), @(CGRectGetMidY(f))], @[@0.06, @(CGRectGetMidX(f)), @(CGRectGetMidY(f))]]]];
            fatti++;
        } @catch (NSException *e) { segna([NSString stringWithFormat:@"avviso non letto: %@", e.reason]); }
        [NSThread sleepForTimeInterval:0.6];
    }
    return [NSString stringWithFormat:@"fatto %d", fatti];
}

/// Da quanti secondi l'app non scrive più niente nel registro.
static double silenzio(void) {
    NSDictionary *a = [NSFileManager.defaultManager attributesOfItemAtPath:[kCartella stringByAppendingPathComponent:@"spia.log"] error:nil];
    return a ? -[a.fileModificationDate timeIntervalSinceNow] : 0;
}

static void scorri(id<XCUIElementSnapshot> n, int livello, NSMutableArray *righe) {
    CGRect f = n.frame;
    if (f.size.width > 0 && f.size.height > 0) {
        [righe addObject:@{@"l": @(livello), @"t": @(n.elementType), @"n": n.label ?: @"", @"i": n.identifier ?: @"", @"s": @(n.enabled),
                           @"f": @[@(round(f.origin.x * 10) / 10), @(round(f.origin.y * 10) / 10), @(round(f.size.width * 10) / 10), @(round(f.size.height * 10) / 10)]}];
    }
    for (id<XCUIElementSnapshot> c in n.children) scorri(c, livello + 1, righe);
}

- (NSString *)censimento:(NSString *)nome {
    NSError *e = nil;
    id<XCUIElementSnapshot> s = [_app snapshotWithError:&e];
    if (!s) return [NSString stringWithFormat:@"errore: %@", e];
    NSMutableArray *righe = NSMutableArray.array;
    scorri(s, 0, righe);
    NSData *d = [NSJSONSerialization dataWithJSONObject:righe options:0 error:nil];
    [d writeToFile:[kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"censimento-%@.json", nome]] atomically:YES];
    return [NSString stringWithFormat:@"fatto %lu", (unsigned long)righe.count];
}

- (void)testRobot {
    segna([NSString stringWithFormat:@"neutralizzati %d", neutralizza()]);
    _molla = [[XCUIApplication alloc] initWithBundleIdentifier:@"com.apple.springboard"];
    _app = [[XCUIApplication alloc] initWithBundleIdentifier:@"it.discosizer.jarvis"];
    _app.launchArguments = @[@"-bancoTocco", @"1", @"-bancoCartella", kCartella, @"-indirizzo", @"http://127.0.0.1:9/functions/v1/jarvis"];
    // le pagine dentro Impostazioni si provano in silenzio: EDITH si annuncia a voce, e mentre JARVIS parla un comando scritto è un messaggio
    NSString *prove = [NSString stringWithContentsOfFile:[kCartella stringByAppendingPathComponent:@"prove.txt"] encoding:NSUTF8StringEncoding error:nil] ?: @"";
    NSString *quali = [prove stringByTrimmingCharactersInSet:NSCharacterSet.whitespaceAndNewlineCharacterSet];
    if ([quali hasPrefix:@"fluido"] || [quali isEqualToString:@"strade"] || [quali hasPrefix:@"workshop"] || [quali hasPrefix:@"tocca-"] || [quali hasPrefix:@"scimmia-"] || [quali isEqualToString:@"incroci"] || [quali isEqualToString:@"aperture"] || [quali isEqualToString:@"volo"] || [quali isEqualToString:@"riposo"])
        _app.launchArguments = [_app.launchArguments arrayByAddingObjectsFromArray:@[@"-muto", @"YES", @"-AppleLanguages", @"(it)", @"-AppleLocale", @"it_IT"]];   // in italiano, come il suo telefono
    // gli orari come a Milano (i Mac di GitHub sono a Londra); con l'app compilata per trovare fili e memoria gli errori finiscono qui, e l'app va avanti
    _app.launchEnvironment = @{@"TZ": @"Europe/Rome", @"TSAN_OPTIONS": @"log_path=/tmp/tocco/controllo-fili:verbosity=1:halt_on_error=0:report_signal_unsafe=0",
                               @"ASAN_OPTIONS": @"log_path=/tmp/tocco/controllo-memoria:verbosity=1:halt_on_error=0:detect_container_overflow=0"};
    if ([quali hasPrefix:@"fluidogrande"] && UIDevice.currentDevice.userInterfaceIdiom == UIUserInterfaceIdiomPad) {
        XCUIDevice.sharedDevice.orientation = UIDeviceOrientationLandscapeLeft; [NSThread sleepForTimeInterval:2]; segna(@"in orizzontale");
    }
    segna(@"lancio l'app");
    [_app launch];
    segna(@"app lanciata");
    NSFileManager *fm = NSFileManager.defaultManager;
    NSString *fine = [kCartella stringByAppendingPathComponent:@"fine.txt"];
    long n = 1;
    double limite = 72 * 60, da = CACurrentMediaTime(), ultimo = da, comandato = da;
    while (CACurrentMediaTime() - da < limite) {
        if ([fm fileExistsAtPath:fine]) { segna(@"fine"); break; }
        NSString *cmd = [kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"cmd-%ld.json", n]];
        NSData *d = [NSData dataWithContentsOfFile:cmd];
        if (!d) {
            if (CACurrentMediaTime() - ultimo > 60) {
                ultimo = CACurrentMediaTime();
                segna([NSString stringWithFormat:@"aspetto il comando %ld, app in stato %ld", n, (long)_app.state]);
                if (_app.state != XCUIApplicationStateRunningForeground) { segna(@"app non più davanti: mi fermo"); XCTFail(@"app caduta"); break; }
            }
            // niente comandi e niente righe nuove da un minuto e mezzo: qualcosa si è fermato, e ogni minuto qui si paga
            if (CACurrentMediaTime() - comandato > 90 && silenzio() > 90) {
                segna([NSString stringWithFormat:@"tutto fermo al comando %ld: mi fermo", n]);
                NSData *j = UIImageJPEGRepresentation(XCUIScreen.mainScreen.screenshot.image, 0.6);
                [j writeToFile:[kCartella stringByAppendingPathComponent:@"foto-tutto-fermo.jpg"] atomically:YES];
                break;
            }
            usleep(1500);
            continue;
        }
        ultimo = CACurrentMediaTime(); comandato = ultimo;
        NSDictionary *c = [NSJSONSerialization JSONObjectWithData:d options:0 error:nil];
        if (c[@"rilancia"]) {                   // 2 gen 2027: l'app si chiude e riparte, per misurare un avvio vero: i comandi ricominciano da 1
            segna(@"rilancio l'app");
            [_app terminate]; [NSThread sleepForTimeInterval:1.5];
            for (long k = 1; k <= n + 3; k++) { [fm removeItemAtPath:[kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"cmd-%ld.json", k]] error:nil]; [fm removeItemAtPath:[kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"ok-%ld.txt", k]] error:nil]; }
            [_app launch]; n = 1; comandato = CACurrentMediaTime(); segna(@"app rilanciata");
            continue;
        }
        NSString *esito = @"errore: comando sconosciuto";
        @try {
            if (c[@"dita"]) esito = [self gesto:c[@"dita"]];
            else if (c[@"avvisi"]) esito = [self avvisi];
            else if (c[@"censimento"]) esito = [self censimento:c[@"censimento"]];
            else if (c[@"notifica"]) {              // l'avviso di iOS in cima allo schermo: lo aspetta e lo tocca
                // iOS 18 lo chiama NotificationShortLookView; iOS 27 no: lì si cerca chi porta il testo dell'avviso
                XCUIElement *corto = _molla.otherElements[@"NotificationShortLookView"].firstMatch;
                XCUIElement *testo = [[_molla descendantsMatchingType:XCUIElementTypeAny] matchingPredicate:[NSPredicate predicateWithFormat:@"label CONTAINS[c] 'notifica di prova'"]].firstMatch;
                XCUIElement *n = nil; double da2 = CACurrentMediaTime(); BOOL raccontato = NO;
                while (!n && CACurrentMediaTime() - da2 < [c[@"notifica"] doubleValue]) {
                    if (corto.exists) n = corto; else if (testo.exists) n = testo;
                    if (!n && !raccontato && CACurrentMediaTime() - da2 > 2.6) {
                        raccontato = YES; NSString *a = _molla.debugDescription;
                        [[a substringToIndex:MIN(a.length, (NSUInteger)60000)] writeToFile:[kCartella stringByAppendingPathComponent:@"controllo-molla.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
                    }
                    if (!n) usleep(150000);
                }
                BOOL ce = n != nil;
                segna([NSString stringWithFormat:@"avviso di iOS %@", ce ? (n == corto ? @"toccato" : @"toccato (dal testo)") : @"mai visto"]);
                if (ce) {
                    // l'avviso scende: si tocca quando è fermo e tutto dentro lo schermo
                    CGRect r = CGRectZero; double q = CACurrentMediaTime();
                    while (CACurrentMediaTime() - q < 2.5) {
                        CGRect x = n.exists ? n.frame : CGRectZero; [NSThread sleepForTimeInterval:0.25];
                        if (n.exists && x.origin.y >= 0 && x.size.height > 20 && CGRectEqualToRect(x, n.frame)) { r = x; break; }
                    }
                    segna([NSString stringWithFormat:@"avviso fermo in %@", NSStringFromCGRect(r)]);
                    if (r.size.height > 0) {
                        [[[_molla coordinateWithNormalizedOffset:CGVectorMake(0, 0)] coordinateWithOffset:CGVectorMake(CGRectGetMidX(r), CGRectGetMidY(r))] tap];
                        // toccato davvero, l'avviso se ne va subito: se dopo un secondo è ancora lì, il tocco non è arrivato e si prova dall'elemento
                        [NSThread sleepForTimeInterval:1.0];
                        BOOL ancora = n.exists && n.frame.origin.y >= 0 && n.frame.size.height > 20;
                        segna([NSString stringWithFormat:@"avviso dopo il tocco: %@", ancora ? @"ancora lì" : @"andato via"]);
                        if (ancora) {
                            [n tap];
                            [NSThread sleepForTimeInterval:1.0];
                            BOOL ancora2 = n.exists && n.frame.origin.y >= 0 && n.frame.size.height > 20;
                            segna([NSString stringWithFormat:@"avviso dopo il secondo tocco: %@", ancora2 ? @"ancora lì" : @"andato via"]);
                        }
                    }
                }
                esito = ce ? @"fatto" : @"mai visto";
            }
            else if (c[@"isola"]) {                 // esce col tasto Home, fotografa l'isola piccola, la tiene premuta (si apre), la fotografa, torna nell'app
                NSString *nome = c[@"isola"]; double sec = [c[@"secondi"] doubleValue] ?: 2;
                [XCUIDevice.sharedDevice pressButton:XCUIDeviceButtonHome];
                [NSThread sleepForTimeInterval:sec];
                void (^scatta)(NSString *) = ^(NSString *quale) {
                    NSData *j = UIImageJPEGRepresentation(XCUIScreen.mainScreen.screenshot.image, 0.8);
                    [j writeToFile:[kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"foto-%@-%@.jpg", nome, quale]] atomically:YES];
                };
                scatta(@"piccola");
                double mezzo = UIScreen.mainScreen.bounds.size.width / 2;
                [self gesto:@[@[@[@0, @(mezzo), @30], @[@1.1, @(mezzo), @30]]]];
                [NSThread sleepForTimeInterval:1.4];
                scatta(@"aperta");
                [self gesto:@[@[@[@0, @(mezzo), @640], @[@0.06, @(mezzo), @640]]]];          // un tocco fuori: l'isola si richiude
                [NSThread sleepForTimeInterval:0.8];
                [_app activate];
                esito = @"fatto";
            }
            else if (c[@"davanti"]) {               // l'app era finita dietro a un'altra (Mail, Mappe…): la riporta davanti
                [_app activate];
                double q = CACurrentMediaTime();
                while (_app.state != XCUIApplicationStateRunningForeground && CACurrentMediaTime() - q < 8) usleep(50000);
                esito = @"fatto";
            }
            else if (c[@"casa"]) {                  // esce dall'app col tasto Home, aspetta, la riporta davanti
                [XCUIDevice.sharedDevice pressButton:XCUIDeviceButtonHome];
                [NSThread sleepForTimeInterval:[c[@"casa"] doubleValue]];
                [_app activate];
                esito = @"fatto";
            }
            else if (c[@"passa"]) {                 // il puntatore (iPad col mouse, come sul Mac): si sposta lì sopra senza premere
                NSArray *q = c[@"passa"]; CGPoint dove = CGPointMake([q[0] doubleValue], [q[1] doubleValue]); SEL via = NSSelectorFromString(@"hover");
                id punto = [[_app coordinateWithNormalizedOffset:CGVectorMake(0, 0)] coordinateWithOffset:CGVectorMake(dove.x, dove.y)];
                if ([punto respondsToSelector:via]) { @try { ((void (*)(id, SEL))objc_msgSend)(punto, via); } @catch (NSException *e) { segna([NSString stringWithFormat:@"hover: %@", e.reason]); } }
                esito = [self puntatore:dove];
            }
            else if (c[@"gira"]) {                  // l'iPad in verticale o in orizzontale
                XCUIDevice.sharedDevice.orientation = [c[@"gira"] isEqual:@"verticale"] ? UIDeviceOrientationPortrait : UIDeviceOrientationLandscapeLeft;
                [NSThread sleepForTimeInterval:1.5]; esito = @"fatto";
            }
            else if (c[@"tappa"]) {                 // un tocco in un punto dell'app, anche in orizzontale
                NSArray *q = c[@"tappa"];
                [[[_app coordinateWithNormalizedOffset:CGVectorMake(0, 0)] coordinateWithOffset:CGVectorMake([q[0] doubleValue], [q[1] doubleValue])] tap];
                esito = @"fatto";
            }
            else if (c[@"foto"]) {
                NSData *j = UIImageJPEGRepresentation(XCUIScreen.mainScreen.screenshot.image, 0.6);
                [j writeToFile:[kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"foto-%@.jpg", c[@"foto"]]] atomically:YES];
                esito = @"fatto";
            }
        } @catch (NSException *e) { esito = [NSString stringWithFormat:@"errore: %@", e.reason]; }
        if (![esito hasPrefix:@"fatto"]) segna([NSString stringWithFormat:@"comando %ld: %@", n, esito]);
        [[esito stringByAppendingString:@";"] writeToFile:[kCartella stringByAppendingPathComponent:[NSString stringWithFormat:@"ok-%ld.txt", n]] atomically:YES encoding:NSUTF8StringEncoding error:nil];
        [fm removeItemAtPath:cmd error:nil];
        n++;
    }
    segna([NSString stringWithFormat:@"eseguiti %ld comandi in %.0f s", n - 1, CACurrentMediaTime() - da]);
}
@end
