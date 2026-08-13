require('dotenv').config();

const express = require('express');
const { getToken } = require('./routes/token');
const { handleOutgoing, handleIncoming } = require('./routes/voice');

const app = express();
app.use(express.urlencoded({ extended: false }));
app.use(express.json());

app.get('/token', getToken);
app.post('/voice/outgoing', handleOutgoing);
app.post('/voice/incoming', handleIncoming);

const port = process.env.PORT || 3000;
app.listen(port, () => {
  console.log(`Voice backend listening on port ${port}`);
});
