const fs = require('fs');

function generateWarbleTone(filename, peakAmplitude, durationSec = 3, sampleRate = 44100) {
  const numSamples = sampleRate * durationSec;
  const baseFreq = 1000; // 1kHz center
  const modDepth = 100;  // ±100Hz warble
  const modRate = 5;     // 5Hz modulation

  // WAV header
  const dataSize = numSamples * 2; // 16-bit = 2 bytes per sample
  const fileSize = 44 + dataSize;
  const buf = Buffer.alloc(fileSize);

  // RIFF header
  buf.write('RIFF', 0);
  buf.writeUInt32LE(fileSize - 8, 4);
  buf.write('WAVE', 8);
  // fmt chunk
  buf.write('fmt ', 12);
  buf.writeUInt32LE(16, 16);       // chunk size
  buf.writeUInt16LE(1, 20);        // PCM
  buf.writeUInt16LE(1, 22);        // mono
  buf.writeUInt32LE(sampleRate, 24);
  buf.writeUInt32LE(sampleRate * 2, 28); // byte rate
  buf.writeUInt16LE(2, 32);        // block align
  buf.writeUInt16LE(16, 34);       // bits per sample
  // data chunk
  buf.write('data', 36);
  buf.writeUInt32LE(dataSize, 40);

  // Generate samples with 10ms fade-in and fade-out
  const fadeSamples = Math.floor(sampleRate * 0.01);
  let phase = 0;
  for (let i = 0; i < numSamples; i++) {
    const t = i / sampleRate;
    const instFreq = baseFreq + modDepth * Math.sin(2 * Math.PI * modRate * t);
    phase += (2 * Math.PI * instFreq) / sampleRate;
    let sample = Math.sin(phase);
    
    // Fade in/out
    if (i < fadeSamples) sample *= i / fadeSamples;
    if (i > numSamples - fadeSamples) sample *= (numSamples - i) / fadeSamples;
    
    const int16 = Math.round(sample * peakAmplitude);
    buf.writeInt16LE(Math.max(-32768, Math.min(32767, int16)), 44 + i * 2);
  }

  fs.writeFileSync(filename, buf);
  console.log(`Generated ${filename}: amplitude=${peakAmplitude}, size=${buf.length} bytes`);
}

// dB HL levels: amplitude proportional to 10^(dBdiff/20)
// 90 dB HL = max amplitude
// 70 dB HL = 90 - 20 = 20dB less = 10x less amplitude
// 45 dB HL = 70 - 25 = 25dB less = 10^(25/20) = ~17.78x less than 70dB

const amp90 = 32767;
const amp70 = Math.round(amp90 / 10);        // 3277
const amp45 = Math.round(amp70 / 17.78);     // 184

generateWarbleTone('d:/Infant_hearing/infant_hearing_app/assets/audio/boa_90db.wav', amp90);
generateWarbleTone('d:/Infant_hearing/infant_hearing_app/assets/audio/boa_70db.wav', amp70);
generateWarbleTone('d:/Infant_hearing/infant_hearing_app/assets/audio/boa_45db.wav', amp45);

console.log('All 3 BOA audio files generated successfully.');
console.log('Sizes should differ: 90dB is loudest, 45dB is quietest.');
