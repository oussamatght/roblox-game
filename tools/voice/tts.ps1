# Renders voice lines with the Windows built-in text-to-speech voices (System.Speech).
# Input: a JSON file of jobs [{ "out": "...wav", "voice": "Microsoft Zira Desktop", "rate": 0, "text": "..." }].
# Called by tools/voice/gen_voices.py; not meant to be run on its own.
param([Parameter(Mandatory = $true)][string]$Jobs)
Add-Type -AssemblyName System.Speech
$list = Get-Content -Raw -Encoding UTF8 $Jobs | ConvertFrom-Json
$synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
$fmt = New-Object System.Speech.AudioFormat.SpeechAudioFormatInfo(22050, [System.Speech.AudioFormat.AudioBitsPerSample]::Sixteen, [System.Speech.AudioFormat.AudioChannel]::Mono)
$n = 0
foreach ($j in $list) {
    $synth.SelectVoice($j.voice)
    $synth.Rate = [int]$j.rate
    $synth.SetOutputToWaveFile($j.out, $fmt)
    $synth.Speak([string]$j.text)
    $synth.SetOutputToNull()
    $n++
}
$synth.Dispose()
Write-Output "rendered $n"
