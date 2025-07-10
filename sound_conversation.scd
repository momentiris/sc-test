// Simple sound looper with callback structure

// Main initialization callback
~initSoundLooper = {
    "Server booted! Loading buffers...".postln;
    
    // Load buffers with completion callback
    ~sourceBuffer = Buffer.read(s, "sitcom_laugh.wav".resolveRelative, action: {
        "Source buffer loaded successfully!".postln;
        "Source buffer info:".postln;
        ~sourceBuffer.numChannels.postln;
        ~sourceBuffer.numFrames.postln;
        ~sourceBuffer.sampleRate.postln;
        
        // Allocate buffers with EXACT same size AND sample rate as source
        ~bufferA = Buffer.alloc(s, ~sourceBuffer.numFrames, ~sourceBuffer.numChannels, { |bufA|
            "Buffer A allocated".postln;
            ~bufferA = bufA;  // Assign the actual buffer object
            // Set sample rate to match source
            ~bufferA.sampleRate = ~sourceBuffer.sampleRate;
            ~bufferB = Buffer.alloc(s, ~sourceBuffer.numFrames, ~sourceBuffer.numChannels, { |bufB|
                "Buffer B allocated".postln;
                ~bufferB = bufB;  // Assign the actual buffer object
                // Set sample rate to match source
                ~bufferB.sampleRate = ~sourceBuffer.sampleRate;
                "Both buffers ready, starting conversation...".postln;
                ("  Frames: " ++ ~sourceBuffer.numFrames).postln;
                ("  Channels: " ++ ~sourceBuffer.numChannels).postln;
                ("  Sample rate: " ++ ~sourceBuffer.sampleRate).postln;
                ~startConversation.value;
            });
        });
    });
    
    // Note: Buffer sizes will be set after source buffer loads
    ~bufferA = nil;
    ~bufferB = nil;
    
    // Conversation state
    ~currentEntity = \A;  // Which entity is currently active
    ~conversationActive = false;

    // Define SynthDefs
    ~setupSynthDefs.value;
    
    // Define control functions
    ~setupControlFunctions.value;
    
    "Sound conversation machine ready!".postln;
    "Commands:".postln;
    "  ~startConversation.value - Start entity conversation".postln;
    "  ~play.value             - Play source once".postln;
    "  ~stop.value             - Stop conversation".postln;
    "  ~testBeep.value         - Test audio".postln;
};

// SynthDef setup function
~setupSynthDefs = {
    // Play file once
    SynthDef(\playFile, {
        arg buf, out=0, amp=0.7;
        var sig = PlayBuf.ar(2, buf, BufRateScale.kr(buf), doneAction: 2);
        Out.ar(out, sig * amp);
    }).add;

    // Entity A processor - true callback when done
    SynthDef(\entityA, {
        arg inBuf, outBuf, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 0);
        var done = Done.kr(sig);
        // For now, just pass through - later we can add effects here  
        Out.ar(0, sig * amp);
        // True callback when PlayBuf actually finishes
        SendReply.kr(done, '/entityA_done', [BufFrames.kr(inBuf)]);
        // Debug: send a message immediately when synth starts
        SendReply.kr(Impulse.kr(0), '/entityA_started', [BufFrames.kr(inBuf)]);
        // Free synth when done
        FreeSelf.kr(done);
    }).add;

    // Entity B processor - true callback when done
    SynthDef(\entityB, {
        arg inBuf, outBuf, amp=0.5;
        var sig = PlayBuf.ar(2, inBuf, BufRateScale.kr(inBuf), loop: 0, doneAction: 0);
        var done = Done.kr(sig);
        // For now, just pass through - later we can add effects here
        Out.ar(0, sig * amp);
        // True callback when PlayBuf actually finishes
        SendReply.kr(done, '/entityB_done', [BufFrames.kr(inBuf)]);
        // Debug: send a message immediately when synth starts
        SendReply.kr(Impulse.kr(0), '/entityB_started', [BufFrames.kr(inBuf)]);
        // Free synth when done
        FreeSelf.kr(done);
    }).add;
    
    "SynthDefs loaded.".postln;
};

// Set up callback responders FIRST (before it's called)
~setupEntityCallbacks = {
        "ENTERING setupEntityCallbacks function...".postln;
        // Clean up any existing responders
        if(~entityAResponder.notNil) { ~entityAResponder.free };
        if(~entityBResponder.notNil) { ~entityBResponder.free };
        if(~debugResponderA.notNil) { ~debugResponderA.free };
        if(~debugResponderB.notNil) { ~debugResponderB.free };
        "Existing responders cleaned up.".postln;
        
        // Debug responders with confirmation
        ~debugResponderA = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity A started! msg: " ++ msg).postln;
        }, '/entityA_started');
        "Debug responder A created: ".post; ~debugResponderA.postln;
        
        ~debugResponderB = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity B started! msg: " ++ msg).postln;
        }, '/entityB_started');
        "Debug responder B created: ".post; ~debugResponderB.postln;
        
        // Entity A done callback with confirmation
        ~entityAResponder = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity A finished! msg: " ++ msg).postln;
            "Entity A finished, copying to Entity B".postln;
            // Clear synth reference so new ones can be created
            ~entityA = nil;
            if(~conversationActive) {
                // Use RecordBuf to copy A's audio to B
                fork {
                    0.1.wait; // Brief delay
                    ~copyAtoB = {
                        var sig = PlayBuf.ar(2, ~bufferA, BufRateScale.kr(~bufferA), doneAction: 2);
                        RecordBuf.ar(sig, ~bufferB, 0, 1, 0, 1, 0, 1);
                    }.play;
                    1.wait; // Wait for copy to complete
                    "A->B copy complete, switching to Entity B".postln;
                    ~currentEntity = \B;
                    ~nextEntityTurn.value;
                };
            };
        }, '/entityA_done');
        "Entity A responder created: ".post; ~entityAResponder.postln;
        
        // Entity B done callback with confirmation
        ~entityBResponder = OSCFunc({ |msg, time, addr, recvPort|
            ("Debug: Entity B finished! msg: " ++ msg).postln;
            "Entity B finished, copying to Entity A".postln;
            // Clear synth reference so new ones can be created
            ~entityB = nil;
            if(~conversationActive) {
                // Use RecordBuf to copy B's audio to A
                fork {
                    0.1.wait; // Brief delay
                    ~copyBtoA = {
                        var sig = PlayBuf.ar(2, ~bufferB, BufRateScale.kr(~bufferB), doneAction: 2);
                        RecordBuf.ar(sig, ~bufferA, 0, 1, 0, 1, 0, 1);
                    }.play;
                    1.wait; // Wait for copy to complete
                    "B->A copy complete, switching to Entity A".postln;
                    ~currentEntity = \A;
                    ~nextEntityTurn.value;
                };
            };
        }, '/entityB_done');
        "Entity B responder created: ".post; ~entityBResponder.postln;
        
        "Entity callbacks set up.".postln;
};

// Control functions setup
~setupControlFunctions = {
    "About to set up OSC responders...".postln;
    // Set up OSC responders for entity callbacks
    ~setupEntityCallbacks.value;
    "OSC responders setup complete.".postln;
    
    // Test beep function
    ~testBeep = {
        "Testing beep...".postln;
        {SinOsc.ar(440, 0, 0.3) * EnvGen.kr(Env.perc, doneAction: 2)}.play;
    };

    // Play function
    ~play = {
        "Starting playback...".postln;
        ~synth = Synth(\playFile, [\buf, ~sourceBuffer]);
        "Synth created:".postln;
        ~synth.postln;
    };

    // Start conversation between entities
    ~startConversation = {
        "Starting conversation...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Debug buffer states
        ("Source buffer: " ++ ~sourceBuffer).postln;
        ("Buffer A: " ++ ~bufferA).postln;
        ("Buffer B: " ++ ~bufferB).postln;
        
        // TEST: Skip buffer copying for now, use source buffer directly
        "Testing with source buffer directly...".postln;
        ~conversationActive = true;
        ~currentEntity = \A;
        ~nextEntityTurn.value;
    };
    
    // Handle entity turns (no more timers!)
    ~nextEntityTurn = {
        if(~conversationActive) {
            // Guard against multiple simultaneous synths
            if(~currentEntity == \A && ~entityA.isNil) {
                "Entity A's turn...".postln;
                ("Debug: TEST - Using source buffer directly: " ++ ~sourceBuffer).postln;
                ~entityA = Synth(\entityA, [\inBuf, ~sourceBuffer]); // TEST: Use source buffer
                ("Debug: Created Entity A synth: " ++ ~entityA).postln;
            } {
                if(~currentEntity == \B && ~entityB.isNil) {
                    "Entity B's turn...".postln;
                    ("Debug: TEST - Entity B also using source buffer: " ++ ~sourceBuffer).postln;
                    ~entityB = Synth(\entityB, [\inBuf, ~sourceBuffer]); // TEST: Also use source buffer
                    ("Debug: Created Entity B synth: " ++ ~entityB).postln;
                } {
                    ("Debug: Skipping turn - synth already running. A: " ++ ~entityA ++ " B: " ++ ~entityB).postln;
                };
            };
        } {
            "Debug: Conversation not active, skipping turn".postln;
        };
    };

    // Stop conversation
    ~stopConversation = {
        "Stopping conversation...".postln;
        ~conversationActive = false;
        
        // Free entity synths gracefully
        [~entityA, ~entityB, ~synth].do { |synth|
            if(synth.notNil) {
                try {
                    synth.free;
                    ("Freed: " ++ synth).postln;
                } {
                    ("Synth already freed: " ++ synth).postln;
                };
            };
        };
        
        // Clean up OSC responders
        if(~entityAResponder.notNil) { ~entityAResponder.free; ~entityAResponder = nil };
        if(~entityBResponder.notNil) { ~entityBResponder.free; ~entityBResponder = nil };
        if(~debugResponderA.notNil) { ~debugResponderA.free; ~debugResponderA = nil };
        if(~debugResponderB.notNil) { ~debugResponderB.free; ~debugResponderB = nil };
        
        // Small delay to let individual frees complete
        0.1.wait;
        
        // Clear references
        ~entityA = nil;
        ~entityB = nil;
        ~synth = nil;
        ~currentEntity = \A;
        "Conversation stopped.".postln;
    };
    
    // Keep old name for convenience
    ~stop = ~stopConversation;
    
    "Control functions loaded.".postln;
    // Conversation will start automatically when buffer is loaded
    // ~stop.value;
    // ~play.value;
    // ~testBeep.value;
};

// Boot server and initialize
s.waitForBoot(~initSoundLooper);
s.queryAllNodes;