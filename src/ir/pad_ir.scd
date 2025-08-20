// Pad IR to power-of-2 length for better PartConv compatibility
(
~padIR = {
    var originalPath = "/Users/andlundq/dev/sitcomhaha/src/ir/4-44k.wav";
    var paddedPath = "/Users/andlundq/dev/sitcomhaha/src/ir/4-44k-padded.wav";
    
    // Load original IR
    var originalBuf = Buffer.read(Server.default, originalPath, action: { |buf|
        var originalFrames = buf.numFrames;
        var targetFrames = 65536; // Specific power-of-2 length
        
        ("Original IR: " ++ originalFrames ++ " frames").postln;
        ("Target length: " ++ targetFrames ++ " frames").postln;
        
        if(targetFrames > originalFrames) {
            ("Padding with: " ++ (targetFrames - originalFrames) ++ " zeros").postln;
        } {
            ("Truncating by: " ++ (originalFrames - targetFrames) ++ " frames").postln;
        };
        
        // Create target buffer  
        var framesToCopy = min(originalFrames, targetFrames);
        var processedBuf = Buffer.alloc(Server.default, targetFrames, 1);
        buf.copyData(processedBuf, 0, 0, framesToCopy);
        
        // Write processed version
        processedBuf.write(paddedPath, "wav", "float", action: {
            "Processed IR saved as: 4-44k-padded.wav".postln;
            
            // Clean up
            buf.free;
            processedBuf.free;
        });
    });
};

// Run the padding
if(Server.default.serverRunning) {
    ~padIR.value;
} {
    "Boot server first, then run ~padIR.value".postln;
    Server.default.boot;
    Server.default.doWhenBooted({ ~padIR.value; });
};
)
