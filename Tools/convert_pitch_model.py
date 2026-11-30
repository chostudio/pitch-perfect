"""Convert CREPE tiny (torchcrepe weights, MIT) to Core ML for PitchPerfect's MLPitchDetector.

Usage (Python 3.12):
    uv venv -p 3.12 .venv && VIRTUAL_ENV=.venv uv pip install torch==2.7.0 torchcrepe coremltools numpy
    .venv/bin/python Tools/convert_pitch_model.py tiny PitchPerfect/Resources/PitchModel.mlpackage
    xcodegen generate

Input: 1024 samples at 16 kHz, zero mean and unit variance. Output: 360-bin pitch salience,
20 cents per bin from 1997.38 cents. The script checks the Core ML output against PyTorch.

Core ML miscomputes conv2d with a tall (k, 1) kernel and stride > 1 along height (CREPE's first
layer is 512x1, stride 4). The same network with the long axis moved to width converts exactly,
so the weights are transposed and the network rebuilt that way before tracing.
"""
import os, sys, torch, torchcrepe, coremltools as ct, numpy as np, torch.nn.functional as F
cap = sys.argv[1] if len(sys.argv) > 1 else "tiny"
out = sys.argv[2] if len(sys.argv) > 2 else f"PitchModel-{cap}.mlpackage"
src = torchcrepe.Crepe(cap)
src.load_state_dict(torch.load(os.path.join(os.path.dirname(torchcrepe.__file__), "assets", f"{cap}.pth"), map_location="cpu"))
src.eval()

class WidthCrepe(torch.nn.Module):
    def __init__(self, s):
        super().__init__()
        self.convs = torch.nn.ModuleList()
        self.bns = torch.nn.ModuleList()
        for i in range(1, 7):
            c = getattr(s, f"conv{i}")
            t = torch.nn.Conv2d(c.in_channels, c.out_channels, (1, c.kernel_size[0]), (1, c.stride[0]))
            t.weight.data = c.weight.data.permute(0, 1, 3, 2).clone()
            t.bias.data = c.bias.data.clone()
            self.convs.append(t)
            self.bns.append(getattr(s, f"conv{i}_BN"))
        self.classifier = s.classifier
        self.in_features = s.in_features
    def forward(self, x):
        x = x.reshape(1, 1, 1, 1024)
        for i, (conv, bn) in enumerate(zip(self.convs, self.bns)):
            pad = (254, 254, 0, 0) if i == 0 else (31, 32, 0, 0)
            x = F.max_pool2d(bn(F.relu(conv(F.pad(x, pad)))), (1, 2), (1, 2))
        x = x.permute(0, 3, 1, 2).reshape(1, self.in_features)
        return torch.sigmoid(self.classifier(x))

model = WidthCrepe(src).eval()
[p.requires_grad_(False) for p in model.parameters()]
x = np.random.randn(1, 1024).astype(np.float32)
with torch.no_grad():
    a = src(torch.from_numpy(x)).numpy(); b = model(torch.from_numpy(x)).numpy()
print("rebuilt vs original torch max diff", float(np.abs(a - b).max()))

ml = ct.convert(torch.jit.trace(model, torch.from_numpy(x)), inputs=[ct.TensorType(name="audio", shape=(1, 1024))],
                outputs=[ct.TensorType(name="salience")], minimum_deployment_target=ct.target.iOS17,
                compute_precision=ct.precision.FLOAT16)
ml.short_description = f"CREPE {cap} (torchcrepe weights, MIT): 1024 samples at 16 kHz to 360-bin pitch salience"
ml.save(out)
q = ml.predict({"audio": x})["salience"]
print("coreml vs torch max diff", float(np.abs(a - q).max()))
t = np.arange(1024) / 16000
for hz in [110, 220, 440]:
    s = np.sin(2 * np.pi * hz * t).astype(np.float32); s = (s - s.mean()) / s.std()
    p = ml.predict({"audio": s[None]})["salience"][0]
    cents = 1997.3794 + 20 * np.arange(360)
    print(hz, "Hz -> coreml peak", round(10 * 2 ** (cents[p.argmax()] / 1200), 1))
