import express from 'express';
import path from 'path';
import { fileURLToPath } from 'url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);

const app = express();
const PORT = Number(process.env.PORT) || 3000;

app.use((req,res,next)=>{ res.setHeader('Cache-Control','no-store, no-cache, must-revalidate'); res.setHeader('Pragma','no-cache'); next(); });
app.use(express.static(__dirname,{etag:false,lastModified:false}));

app.use((req, res) => {
  res.sendFile(path.join(__dirname, 'index.html'));
});

app.listen(PORT, '0.0.0.0', () => {
  console.log(`YKS ARENA listening on http://0.0.0.0:${PORT}`);
});
