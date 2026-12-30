// Il dito sull'Apple Watch simulato (30 dic 2026): apre una schermata, tocca una riga dentro la pagina e guarda se l'app resta ferma.
// Le strade da provare stanno in /tmp/polso/strade.txt, una per riga: «schermata|testo da toccare|variante».
#import <XCTest/XCTest.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
static double adesso(void) { return NSProcessInfo.processInfo.systemUptime; }
static NSString *const kDove = @"/tmp/polso";
static void segna(NSString *s) {
    NSString *f = [kDove stringByAppendingPathComponent:@"robot.log"], *r = [NSString stringWithFormat:@"%.1f %@\n", adesso(), s];
    NSFileHandle *h = [NSFileHandle fileHandleForWritingAtPath:f];
    if (h) { [h seekToEndOfFile]; [h writeData:[r dataUsingEncoding:NSUTF8StringEncoding]]; [h closeFile]; } else [r writeToFile:f atomically:YES encoding:NSUTF8StringEncoding error:nil];
    NSLog(@"DITO %@", s);
}
static NSString *leggi(NSString *n) { return [NSString stringWithContentsOfFile:[kDove stringByAppendingPathComponent:n] encoding:NSUTF8StringEncoding error:nil] ?: @""; }
static void togli(NSString *n) { [NSFileManager.defaultManager removeItemAtPath:[kDove stringByAppendingPathComponent:n] error:nil]; }
static BOOL aspetta(NSString *n, double s) { double da = adesso(); while (adesso() - da < s) { if (leggi(n).length) return YES; usleep(100000); } return NO; }
// la fotografia la fa il Mac da fuori: anche con l'app bloccata
static void foto(NSString *n) {
    [n writeToFile:[kDove stringByAppendingPathComponent:@"foto.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
    double da = adesso(); while (adesso() - da < 20 && leggi(@"foto.txt").length) usleep(80000);        // la prima fotografia può metterci più di 6 secondi
}

/// XCTest aspetta che l'app stia ferma prima e dopo ogni gesto: qui l'app si muove sempre, e non si aspetta mai (come DitoRobot.m).
static int neutralizza(void) {
    int fatti = 0;
    unsigned n = 0;
    Class *tutte = objc_copyClassList(&n);
    for (unsigned i = 0; i < n; i++) {
        if (strncmp(class_getName(tutte[i]), "XC", 2) != 0) continue;
        unsigned m = 0;
        Method *metodi = class_copyMethodList(tutte[i], &m);
        for (unsigned j = 0; j < m; j++) {
            if ([NSStringFromSelector(method_getName(metodi[j])) rangeOfString:@"waitForQuiescence" options:NSCaseInsensitiveSearch].location == NSNotFound) continue;
            const char *tipo = method_getTypeEncoding(metodi[j]);
            char r = tipo ? tipo[0] : '?';
            IMP nuova = NULL;
            if (r == 'v') nuova = imp_implementationWithBlock(^(id io) { });
            else if (r == 'B' || r == 'c') nuova = imp_implementationWithBlock(^BOOL(id io) { return YES; });
            if (nuova) { method_setImplementation(metodi[j], nuova); fatti++; }
        }
        free(metodi);
    }
    free(tutte);
    return fatti;
}

@interface DitoPolso : XCTestCase
@end
@implementation DitoPolso
- (void)testStrade {
    self.continueAfterFailure = YES;
    segna([NSString stringWithFormat:@"neutralizzati %d", neutralizza()]);
    NSInteger n = 0;
    for (NSString *riga in [leggi(@"strade.txt") componentsSeparatedByString:@"\n"]) {
        NSArray<NSString *> *c = [riga componentsSeparatedByString:@"|"];
        if (c.count < 3) continue;
        n++;
        for (NSString *f in @[@"fatto.txt", @"fermo.txt", @"davanti.txt", @"registro.txt", @"azzera.txt", @"foto.txt"]) togli(f);
        @try {
            XCUIApplication *app = [[XCUIApplication alloc] initWithBundleIdentifier:@"it.discosizer.jarvis.watchkitapp"];
            app.launchEnvironment = @{@"TZ": @"Europe/Rome", @"POLSO": @"1", @"POLSO_CARTELLA": kDove, @"POLSO_RESTA": @"1", @"POLSO_SOLE": c[0], @"POLSO_VARIANTE": c[2]};
            [app launch];
            if (!aspetta(@"fatto.txt", 40)) { segna([NSString stringWithFormat:@"%@: la schermata non si è aperta (ferma)", riga]); foto([NSString stringWithFormat:@"%02ld-%@-ferma", (long)n, c[0]]); [app terminate]; continue; }
            NSString *aperta = leggi(@"fatto.txt");
            XCUIElement *e = [[app descendantsMatchingType:XCUIElementTypeAny] matchingPredicate:[NSPredicate predicateWithFormat:@"label BEGINSWITH[c] %@ AND elementType != %d", c[1], XCUIElementTypeStaticText]].firstMatch;
            NSInteger giri = 0; CGRect r = CGRectZero; BOOL trovata = NO;
            CGFloat alto = app.frame.size.height;
            BOOL soloScorre = [c[1] isEqualToString:@"-"];
            if (soloScorre) {
                for (giri = 0; giri < 14; giri++) {
                    XCUICoordinate *su = [app coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.78)], *giu = [app coordinateWithNormalizedOffset:CGVectorMake(0.5, 0.5)];
                    [(giri % 2 ? giu : su) pressForDuration:0.05 thenDragToCoordinate:(giri % 2 ? su : giu) withVelocity:120 thenHoldForDuration:0.35];
                    [NSThread sleepForTimeInterval:0.7];
                }
                trovata = YES;
            }
            // si scorre a passi corti, e se la riga è già passata si torna indietro
            while (!soloScorre && giri < 26 && app.state == XCUIApplicationStateRunningForeground) {
                BOOL ce = e.exists; r = ce ? e.frame : CGRectZero;
                if (ce && CGRectGetMidY(r) > 62 && CGRectGetMidY(r) < alto - 22) { trovata = YES; break; }
                BOOL indietro = ce && CGRectGetMidY(r) <= 62;
                XCUICoordinate *da = [app coordinateWithNormalizedOffset:CGVectorMake(0.5, indietro ? 0.5 : 0.78)], *fino = [app coordinateWithNormalizedOffset:CGVectorMake(0.5, indietro ? 0.72 : 0.5)];
                // 30 dic: piano e fermandosi in fondo, se no l'elenco prosegue da solo e la riga cercata passa oltre («Periodo»)
                if ([da respondsToSelector:@selector(pressForDuration:thenDragToCoordinate:withVelocity:thenHoldForDuration:)])
                    [da pressForDuration:0.05 thenDragToCoordinate:fino withVelocity:120 thenHoldForDuration:0.35];
                else [da pressForDuration:0.05 thenDragToCoordinate:fino];
                [NSThread sleepForTimeInterval:0.7]; giri++;
            }
            if (!trovata) { segna([NSString stringWithFormat:@"%@: non trovo «%@» dopo %ld scorrimenti, app in stato %ld", riga, c[1], (long)giri, (long)app.state]); foto([NSString stringWithFormat:@"%02ld-%@-non-trovata", (long)n, c[0]]); [app terminate]; continue; }
            [@"via" writeToFile:[kDove stringByAppendingPathComponent:@"azzera.txt"] atomically:YES encoding:NSUTF8StringEncoding error:nil];
            [NSThread sleepForTimeInterval:0.5];
            // il tocco a coordinate non aspetta che l'app si calmi (qui dentro qualcosa si muove sempre)
            if (!soloScorre) [[[app coordinateWithNormalizedOffset:CGVectorMake(0, 0)] coordinateWithOffset:CGVectorMake(CGRectGetMidX(r), CGRectGetMidY(r))] tap];
            // lo stato dell'app dopo il tocco, ogni 0,4 secondi: 4 davanti, 3 e 2 dietro, 1 non c'è più
            NSMutableString *stati = [NSMutableString string];
            for (int k = 0; k < 8; k++) { [NSThread sleepForTimeInterval:0.4]; [stati appendFormat:@"%ld", (long)app.state]; }
            NSString *dopo = leggi(@"fermo.txt"), *davanti = [leggi(@"davanti.txt") stringByAppendingFormat:@" · stati %@", stati];
            NSArray *v = [dopo componentsSeparatedByString:@" "];
            BOOL ferma = v.count > 1 && [v[1] integerValue] > 1500;
            foto([NSString stringWithFormat:@"%02ld-%@-%@-v%@", (long)n, c[0], [[c[1] lowercaseString] stringByReplacingOccurrencesOfString:@" " withString:@"-"], c[2]]);
            segna([NSString stringWithFormat:@"%@: aperta %@ ms · toccata %@ (scorrimenti %ld) · ferma al massimo %@ ms, adesso %@ · davanti %@%@", riga, aperta, NSStringFromCGRect(r), (long)giri, v.firstObject, v.lastObject, davanti, ferma ? @" · BLOCCATA" : @""]);
            if (ferma) { [NSThread sleepForTimeInterval:8]; segna([NSString stringWithFormat:@"   dopo altri 8 s: %@", leggi(@"fermo.txt")]); }
            [app terminate];
        } @catch (NSException *x) { segna([NSString stringWithFormat:@"%@: errore %@", riga, x.reason]); foto([NSString stringWithFormat:@"%02ld-%@-errore", (long)n, c[0]]); }
    }
    segna(@"fine");
}
@end
