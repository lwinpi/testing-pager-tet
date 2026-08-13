const VoiceResponse = require('twilio').twiml.VoiceResponse;

// Twilio POSTs here (the TwiML App's Voice Request URL) whenever the app
// places a call via ConnectOptions. `To` comes from builder.params in
// CallManager.performVoiceCall on the iOS side.
function handleOutgoing(req, res) {
  const to = req.body.To;
  const response = new VoiceResponse();

  if (to) {
    const dial = response.dial({ callerId: process.env.TWILIO_CALLER_ID_NUMBER });
    dial.number(to);
  } else {
    response.say('No destination number was provided.');
  }

  res.type('text/xml').send(response.toString());
}

// Twilio POSTs here (the phone number's "A call comes in" webhook) for
// every inbound call to the ported/purchased number. Single-user MVP:
// always ring the one app identity configured via APP_CLIENT_IDENTITY.
function handleIncoming(req, res) {
  const response = new VoiceResponse();
  const dial = response.dial({ callerId: req.body.From });
  dial.client(process.env.APP_CLIENT_IDENTITY);
  res.type('text/xml').send(response.toString());
}

module.exports = { handleOutgoing, handleIncoming };
