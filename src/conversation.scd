// Conversation logic for Sound Conversation System

// Only track the manual synth for ~play function
~synth = nil;

// Entity starting functions that take input buffers as parameters
~startEntityA = { |inputBuffer|
    var outputBuffer = Buffer.alloc(s, inputBuffer.numFrames, inputBuffer.numChannels);
    outputBuffer.sampleRate = s.sampleRate;
    
    ("Debug: Entity A using " ++ inputBuffer ++ " as input, " ++ outputBuffer ++ " as output").postln;
    Synth(\entityProcessor, [\inBuf, inputBuffer, \outBuf, outputBuffer, \entityID, 0]);
    "Entity A synth created".postln;
};

~startEntityB = { |inputBuffer|
    var outputBuffer = Buffer.alloc(s, inputBuffer.numFrames, inputBuffer.numChannels);
    outputBuffer.sampleRate = s.sampleRate;
    
    ("Debug: Entity B using " ++ inputBuffer ++ " as input, " ++ outputBuffer ++ " as output").postln;
    Synth(\entityProcessor, [\inBuf, inputBuffer, \outBuf, outputBuffer, \entityID, 1]);
    "Entity B synth created".postln;
};

// Set up callback responders ONCE during initialization
~setupEntityCallbacks = {
    "Setting up OSC callbacks...".postln;
    
    // Generic entity started responder
    OSCFunc({ |msg, time, addr, recvPort|
        var entityID = msg[3];
        ("Debug: Entity " ++ entityID ++ " started! msg: " ++ msg).postln;
    }, '/entity_started');
    
    // Generic entity done responder - routes based on entityID
    OSCFunc({ |msg, time, addr, recvPort|
        var entityID, outputBufferID, numFrames, numChannels, outputBuffer;
        
        ("Entity finished! Full message: " ++ msg).postln;
        
        entityID = msg[3];
        outputBufferID = msg[4];
        numFrames = msg[5];
        numChannels = msg[6];
        
        if(entityID.notNil && outputBufferID.notNil && numFrames.notNil && numChannels.notNil) {
            entityID = entityID.asInteger;
            outputBufferID = outputBufferID.asInteger;
            numFrames = numFrames.asInteger;
            numChannels = numChannels.asInteger;
            
            // Create Buffer reference with metadata
            outputBuffer = Buffer(s, 
                numFrames: numFrames, 
                numChannels: numChannels, 
                bufnum: outputBufferID
            );
            
            // Route based on which entity finished
            if(entityID == 0) {
                // Entity A finished → start Entity B
                fork {
                    0.1.wait; // Brief delay for cleanup
                    "Entity A → Entity B".postln;
                    ~startEntityB.value(outputBuffer);
                };
            } {
                // Entity B finished → start Entity A
                fork {
                    0.1.wait; // Brief delay for cleanup
                    "Entity B → Entity A".postln;
                    ~startEntityA.value(outputBuffer);
                };
            };
        } {
            "ERROR: Missing buffer metadata in message!".postln;
        };
    }, '/entity_done');
    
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