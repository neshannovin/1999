from pathlib import Path
import shutil
shutil.copyfile('ci/verify.js','web/verify.js')
p=Path('web/index.html')
p.write_text(p.read_text(encoding='utf8').replace('</html>','<script src="verify.js"></script></html>'),encoding='utf8')
