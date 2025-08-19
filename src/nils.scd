(
    s.waitForBoot {
        b = Buffer.read(s,"/Users/andlundq/dev/sitcomhaha/src/asdf2.wav" ); // Replace with your file
    
        x = {
            var sig, loop, dur, t, distAmt, clip, fold, crush, gate, degraded;
    
            // Playback
            dur = BufDur.kr(b);
            loop = PlayBuf.ar(1, b, BufRateScale.kr(b), loop: 1);
    
            // Time from 0 to 1 over ~60 seconds
            t = Line.kr(0, 1, 60);
    
            // Increasing distortion intensity
            distAmt = t; // 0 to 1
    
            // Add various distortion layers
            clip = loop.clip2(0.3 - distAmt * 0.25); // clip harder
            fold = loop.fold2(0.9 - distAmt * 0.8);  // tighter fold
            crush = Decimator.ar(loop, 44100 - (distAmt * 40000), 16 - (distAmt * 14)); // lo-fi
            gate = loop * LFNoise0.kr(10 + (distAmt * 90)).range(0.3, 1); // choppy gate
    
            // Mix all layers
            degraded = Mix.new([
                loop * (1 - distAmt), // original fades out
                clip * 0.2,
                fold * 0.2,
                crush * 0.3,
                gate * 0.3
            ]);
    
            // Output
            (degraded * 0.5).dup // stereo
        }.play;
    };
    )