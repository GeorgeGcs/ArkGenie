const { createLoader } = require('./ets-loader.cjs');

function loadChatContent(clock = globalThis) {
  const load = createLoader({clock});
  const genui = {
    ...load('genui/src/main/ets/model/A2uiMessage.ets'),
    ...load('genui/src/main/ets/model/A2uiStream.ets'),
    ...load('genui/src/main/ets/A2uiCardStream.ets'),
    ...load('genui/src/main/ets/A2uiClient.ets'),
    ...load('genui/src/main/ets/A2uiRendererController.ets')
  };
  const withGenui = createLoader({clock, mocks: {'@arkgenie/genui': genui}});
  return {
    ...genui,
    ...withGenui('chat-ui/src/main/ets/components/ChatContentParser.ets'),
    ...withGenui('entry/src/main/ets/config/DemoReplies.ets'),
    ...load('core/src/main/ets/transport/MockTransport.ets')
  };
}

module.exports = { loadChatContent };
