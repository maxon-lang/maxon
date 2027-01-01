// A window of AppKit behind a plain C interface, which macos.maxon declares. README.md has the command that makes its library.
//
// Sizes are in pixels, as on the other systems. AppKit's own are in points, of which a Retina display has two pixels each way.

#import <AppKit/AppKit.h>
#import <QuartzCore/QuartzCore.h>

// What happened, as EventKind of macos.maxon numbers it.
enum { keyEvent = 1, resizedEvent = 2, postedEvent = 3, closedEvent = 4 };

typedef void (*Report)(int32_t kind, int32_t first, int32_t second);

@class WindowDelegate;

static NSWindow *window;
static WindowDelegate *delegate;
static Report report;

static void reportSize(void) {
	NSSize size = [window.contentView convertRectToBacking:window.contentView.bounds].size;
	report(resizedEvent, (int32_t)size.width, (int32_t)size.height);
}

@interface WindowDelegate : NSObject <NSApplicationDelegate, NSWindowDelegate>
@end

@implementation WindowDelegate
- (void)windowDidResize:(NSNotification *)note {
	reportSize();
}

// The window was moved to a display with another number of pixels in a point.
- (void)windowDidChangeBackingProperties:(NSNotification *)note {
	reportSize();
}

// The program closes the window, once it has read the event.
- (BOOL)windowShouldClose:(NSWindow *)sender {
	report(closedEvent, 0, 0);
	return NO;
}

// Quit, in the Dock or at a log-out, which this answer stops. To say yes would end the process within the call that the program waits for.
- (NSApplicationTerminateReply)applicationShouldTerminate:(NSApplication *)sender {
	report(closedEvent, 0, 0);
	return NSTerminateCancel;
}
@end

void window_resize(int32_t width, int32_t height) {
	@autoreleasepool {
		CGFloat scale = window.backingScaleFactor;
		[window setContentSize:NSMakeSize(width / scale, height / scale)];
	}
}

// A quiet window lies behind all others and takes neither the keyboard nor the mouse.
void window_open(const char *title, int32_t width, int32_t height, bool quiet, Report onEvent) {
	// AppKit makes objects that only a pool frees, and no pool is there unless the C function has its own.
	@autoreleasepool {
		[NSApplication sharedApplication];
		[NSApp setActivationPolicy:quiet ? NSApplicationActivationPolicyAccessory : NSApplicationActivationPolicyRegular];
		report = onEvent;
		delegate = [WindowDelegate new];
		NSApp.delegate = delegate;
		[NSApp finishLaunching];

		window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, width, height)
			styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable
			backing:NSBackingStoreBuffered defer:NO];
		window.releasedWhenClosed = NO;
		window.title = @(title);
		window.contentView.wantsLayer = YES;

		// Only a window that is on its screen knows how many pixels a point has.
		[window center];
		window_resize(width, height);
		[window center];
		window.delegate = delegate;

		if (quiet) {
			window.ignoresMouseEvents = YES;
			[window orderBack:nil];
		} else {
			[window makeKeyAndOrderFront:nil];
			[NSApp activateIgnoringOtherApps:YES];
		}

		reportSize();
	}
}

// Shows a picture of 4 bytes a pixel: blue, green, red and one that is not used. Gives false where there are too few bytes.
bool window_draw(const uint8_t *pixels, size_t bytes, int32_t width, int32_t height) {
	size_t row = (size_t)width * 4;
	if (bytes < row * (size_t)height) return false;

	@autoreleasepool {
		// The pixels are lent for this call alone, and AppKit shows the picture later, so it gets a copy.
		NSData *copy = [NSData dataWithBytes:pixels length:row * (size_t)height];
		CGDataProviderRef provider = CGDataProviderCreateWithCFData((__bridge CFDataRef)copy);
		CGColorSpaceRef colors = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
		CGImageRef image = CGImageCreate(width, height, 8, 32, row, colors,
			(CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little, provider, NULL, false, kCGRenderingIntentDefault);
		window.contentView.layer.contents = (__bridge id)image;
		CGImageRelease(image);
		CGColorSpaceRelease(colors);
		CGDataProviderRelease(provider);
		return true;
	}
}

// Waits for an event until the time is over, and handles all that are there. The window lives only while this runs.
void window_turn(int32_t milliseconds) {
	@autoreleasepool {
		NSDate *until = [NSDate dateWithTimeIntervalSinceNow:milliseconds / 1000.0];
		NSEvent *event;
		while ((event = [NSApp nextEventMatchingMask:NSEventMaskAny untilDate:until inMode:NSDefaultRunLoopMode dequeue:YES])) {
			until = NSDate.distantPast;
			bool ours = event.windowNumber == window.windowNumber;
			if (ours && event.type == NSEventTypeApplicationDefined) {
				report(postedEvent, (int32_t)event.data1, 0);
			} else if (ours && event.type == NSEventTypeKeyDown && event.characters.length > 0) {
				report(keyEvent, [event.characters characterAtIndex:0], 0);
			} else {
				[NSApp sendEvent:event];
			}
		}
	}
}

// Puts an event of the program's own behind those that wait.
void window_post(int32_t number) {
	@autoreleasepool {
		NSEvent *event = [NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint modifierFlags:0 timestamp:0
			windowNumber:window.windowNumber context:nil subtype:0 data1:number data2:0];
		[NSApp postEvent:event atStart:NO];
	}
}

// Does what a click on the close button does.
void window_ask_to_close(void) {
	@autoreleasepool {
		[window performClose:nil];
	}
}

void window_close(void) {
	@autoreleasepool {
		NSApp.delegate = nil;
		window.delegate = nil;
		[window close];
		window = nil;
	}
}

// Only `window check` calls the rest.

void window_size(int32_t *width, int32_t *height) {
	@autoreleasepool {
		NSSize size = [window.contentView convertRectToBacking:window.contentView.bounds].size;
		*width = (int32_t)size.width;
		*height = (int32_t)size.height;
	}
}

// Has Core Animation render the layer as it stands in the window, into pixels laid out as those of window_draw. They are in sRGB too, so
// no colour is converted for the display. Gives false where no bitmap can be made.
bool window_read(uint8_t *pixels, size_t bytes, int32_t width, int32_t height) {
	size_t row = (size_t)width * 4;
	if (bytes < row * (size_t)height) return false;

	@autoreleasepool {
		CGColorSpaceRef colors = CGColorSpaceCreateWithName(kCGColorSpaceSRGB);
		CGContextRef bitmap = CGBitmapContextCreate(pixels, width, height, 8, row, colors,
			(CGBitmapInfo)kCGImageAlphaNoneSkipFirst | kCGBitmapByteOrder32Little);
		CGColorSpaceRelease(colors);
		if (!bitmap) return false;
		CGFloat scale = window.backingScaleFactor;
		CGContextScaleCTM(bitmap, scale, scale);
		[window.contentView.layer renderInContext:bitmap];
		CGContextRelease(bitmap);
		return true;
	}
}
