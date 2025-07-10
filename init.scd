// Initialization logic for Sound Conversation System

// Global buffer variables
~sourceBuffer = nil;
~bufferA = nil;
~bufferB = nil;

// Main initialization callback
~initSoundLooper = {
    "Server booted! Initializing Sound Conversation System...".postln;
    
    // Set up OSC responders ONCE at initialization
    ~setupEntityCallbacks.value;
    
    // Define SynthDefs
    ~setupSynthDefs.value;
    
    // Define control functions
    ~setupControlFunctions.value;
    
    // Load buffers with completion callback
    ~sourceBuffer = Buffer.read(s, "sitcom_laugh.wav".resolveRelative, action: {
        "Source buffer loaded successfully!".postln;
        "Source buffer info:".postln;
        ~sourceBuffer.numChannels.postln;
        ~sourceBuffer.numFrames.postln;
        ~sourceBuffer.sampleRate.postln;
        ("Server sample rate: " ++ s.sampleRate).postln;
        
        // Allocate buffers with SAME size as source but USE SERVER SAMPLE RATE
        ~bufferA = Buffer.alloc(s, ~sourceBuffer.numFrames, ~sourceBuffer.numChannels, { |bufA|
            "Buffer A allocated".postln;
            ~bufferA = bufA;  // Assign the actual buffer object
            // Use SERVER sample rate, not source file sample rate
            ~bufferA.sampleRate = s.sampleRate;
            ~bufferB = Buffer.alloc(s, ~sourceBuffer.numFrames, ~sourceBuffer.numChannels, { |bufB|
                "Buffer B allocated".postln;
                ~bufferB = bufB;  // Assign the actual buffer object
                // Use SERVER sample rate, not source file sample rate
                ~bufferB.sampleRate = s.sampleRate;
                "Both buffers ready, starting conversation...".postln;
                ("  Frames: " ++ ~sourceBuffer.numFrames).postln;
                ("  Channels: " ++ ~sourceBuffer.numChannels).postln;
                ("  Source sample rate: " ++ ~sourceBuffer.sampleRate).postln;
                ("  Server sample rate: " ++ s.sampleRate).postln;
                ("  Buffer A/B sample rate: " ++ ~bufferA.sampleRate).postln;
                ~startConversation.value;
            });
        });
    });
    
    // Note: Buffer sizes will be set after source buffer loads
    ~bufferA = nil;
    ~bufferB = nil;
    
    "Sound conversation machine ready!".postln;
    "Commands:".postln;
    "  ~startConversation.value - Start entity conversation".postln;
    "  ~play.value             - Play source once".postln;
    "  ~stop.value             - Stop conversation".postln;
    "  ~testBeep.value         - Test audio".postln;
}; 