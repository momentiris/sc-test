// Conversation logic for Sound Conversation System

// Only track the manual synth for ~play function
~synth = nil;

// Entity starting functions that take input buffers as parameters
~startEntityA = { |inputBuffer|
    var outputBuffer = Buffer.alloc(s, inputBuffer.numFrames, inputBuffer.numChannels);
    outputBuffer.sampleRate = s.sampleRate;
    
    "Entity A's turn...".postln;
    ("Debug: Entity A using " ++ inputBuffer ++ " as input, " ++ outputBuffer ++ " as output").postln;
    Synth(\entityA, [\inBuf, inputBuffer, \outBuf, outputBuffer]);
    "Entity A synth created".postln;
};

~startEntityB = { |inputBuffer|
    var outputBuffer = Buffer.alloc(s, inputBuffer.numFrames, inputBuffer.numChannels);
    outputBuffer.sampleRate = s.sampleRate;
    
    "Entity B's turn...".postln;
    ("Debug: Entity B using " ++ inputBuffer ++ " as input, " ++ outputBuffer ++ " as output").postln;
    Synth(\entityB, [\inBuf, inputBuffer, \outBuf, outputBuffer]);
    "Entity B synth created".postln;
};

// Set up callback responders ONCE during initialization
~setupEntityCallbacks = {
    "Setting up OSC callbacks...".postln;
    
    // Just create the responders - no need to track them
    OSCFunc({ |msg, time, addr, recvPort|
        ("Debug: Entity A started! msg: " ++ msg).postln;
    }, '/entityA_started');
    
    OSCFunc({ |msg, time, addr, recvPort|
        ("Debug: Entity B started! msg: " ++ msg).postln;
    }, '/entityB_started');
    
    // Entity A done → call Entity B with Entity A's output buffer
    OSCFunc({ |msg, time, addr, recvPort|
        var outputBufferID, numFrames, numChannels, outputBuffer;
        
        ("Entity A finished! Full message: " ++ msg).postln;
        
        outputBufferID = msg[3];
        numFrames = msg[4];
        numChannels = msg[5];
        
        if(outputBufferID.notNil && numFrames.notNil && numChannels.notNil) {
            outputBufferID = outputBufferID.asInteger;
            numFrames = numFrames.asInteger;
            numChannels = numChannels.asInteger;
            
            // Create Buffer reference with metadata
            outputBuffer = Buffer(s, 
                numFrames: numFrames, 
                numChannels: numChannels, 
                bufnum: outputBufferID
            );
            
            
            fork {
                0.1.wait; // Brief delay for cleanup
                "Entity A → Entity B".postln;
                ~startEntityB.value(outputBuffer);
            };
        } {
            "ERROR: Missing buffer metadata in message!".postln;
        };
    }, '/entityA_done');
    
    // Entity B done → call Entity A with Entity B's output buffer
    OSCFunc({ |msg, time, addr, recvPort|
        var outputBufferID, numFrames, numChannels, outputBuffer;
        
        ("Entity B finished! Full message: " ++ msg).postln;
        ("Message length: " ++ msg.size).postln;
        msg.do { |item, index|
            ("msg[" ++ index ++ "] = " ++ item).postln;
        };
        
        outputBufferID = msg[3];
        numFrames = msg[4];
        numChannels = msg[5];
        
        if(outputBufferID.notNil && numFrames.notNil && numChannels.notNil) {
            outputBufferID = outputBufferID.asInteger;
            numFrames = numFrames.asInteger;
            numChannels = numChannels.asInteger;
            
            // Create Buffer reference with metadata
            outputBuffer = Buffer(s, 
                numFrames: numFrames, 
                numChannels: numChannels, 
                bufnum: outputBufferID
            );
            
            ("Entity B finished! Output buffer ID: " ++ outputBufferID ++ 
             ", frames: " ++ numFrames ++ ", channels: " ++ numChannels).postln;
            
            fork {
                0.1.wait; // Brief delay for cleanup
                "Entity B → Entity A".postln;
                ~startEntityA.value(outputBuffer);
            };
        } {
            "ERROR: Missing buffer metadata in message!".postln;
        };
    }, '/entityB_done');
    
    "Entity callbacks set up.".postln;
};

// Control functions
~setupControlFunctions = {
    "Setting up control functions...".postln;
    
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

    // Start conversation - kick off Entity A with source buffer
    ~startConversation = {
        "Starting conversation...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Debug buffer state
        ("Source buffer: " ++ ~sourceBuffer).postln;
        
        // Start with Entity A using source buffer
        "Entity A's turn (first turn)...".postln;
        ("Debug: Entity A using source buffer as input").postln;
        ~startEntityA.value(~sourceBuffer);
    };

    // Stop conversation - just stop creating synths
    ~stopConversation = {
        "Stopping conversation...".postln;
        
        // Free manual synth if running
        if(~synth.notNil) {
            try {
                ~synth.free;
                ("Freed: " ++ ~synth).postln;
            } {
                ("Synth already freed: " ++ ~synth).postln;
            };
        };
        
        // That's it! No more synths will be created
        // OSC responders will just sit there doing nothing
        
        // Clear references
        ~synth = nil;
        "Conversation stopped. (OSC responders still exist but inactive)".postln;
    };
    
    // Keep old name for convenience
    ~stop = ~stopConversation;
    
    "Control functions loaded.".postln;
}; 