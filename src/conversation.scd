// Conversation logic for Sound Conversation System

// Only track the manual synth for ~play function
~synth = nil;

// Generic entity starting function that takes input buffer and entityID
~startEntity = { |inputBuffer, entityID|
    var outputBuffer = Buffer.alloc(s, inputBuffer.numFrames, inputBuffer.numChannels);
    outputBuffer.sampleRate = s.sampleRate;
    
    ("Entity " ++ entityID ++ "'s turn...").postln;
    ("Debug: Entity " ++ entityID ++ " using " ++ inputBuffer ++ " as input, " ++ outputBuffer ++ " as output").postln;
    Synth(\entityProcessor, [\inBuf, inputBuffer, \outBuf, outputBuffer, \entityID, entityID]);
    ("Entity " ++ entityID ++ " synth created").postln;
};

// Convenience functions that call the generic function
~startEntityA = { |inputBuffer| ~startEntity.value(inputBuffer, 0); };
~startEntityB = { |inputBuffer| ~startEntity.value(inputBuffer, 1); };

// Set up callback responders ONCE during initialization
~setupEntityCallbacks = {
    "Setting up OSC callbacks...".postln;
    
    // Generic entity started responder
    OSCFunc({ |msg, time, addr, recvPort|
        var entityID = msg[3].asInteger;
        ("Debug: Entity " ++ entityID ++ " started! msg: " ++ msg).postln;
    }, '/entity_started');
    
    // Generic entity done responder - routes based on entityID
    OSCFunc({ |msg, time, addr, recvPort|
        var entityID, outputBufferID, numFrames, numChannels, outputBuffer;
        
        entityID = msg[3].asInteger;
        
        ("Entity " ++ entityID ++ " finished! Full message: " ++ msg).postln;
        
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
                // Entity 0 finished → start Entity 1
                fork {
                    0.1.wait; // Brief delay for cleanup
                    "Entity 0 → Entity 1".postln;
                    ~startEntityB.value(outputBuffer);
                };
            } {
                // Entity 1 finished → start Entity 0
                fork {
                    0.1.wait; // Brief delay for cleanup
                    "Entity 1 → Entity 0".postln;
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
    
    // Play function
    ~play = {
        "Starting playback...".postln;
        ~synth = Synth(\playFile, [\buf, ~sourceBuffer]);
        "Synth created:".postln;
        ~synth.postln;
    };

    // Start conversation - kick off Entity 0 with source buffer
    ~startConversation = {
        "Starting conversation...".postln;
        "Buffer frames: " ++ ~sourceBuffer.numFrames.postln;
        
        // Debug buffer state
        ("Source buffer: " ++ ~sourceBuffer).postln;
        
        // Start with Entity 0 using source buffer
        "Entity 0's turn (first turn)...".postln;
        ("Debug: Entity 0 using source buffer as input").postln;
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