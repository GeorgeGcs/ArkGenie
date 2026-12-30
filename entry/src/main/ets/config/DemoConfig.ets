import { common } from '@kit.AbilityKit';
import { util } from '@kit.ArkTS';
import { ChatRequest, ChatTransport, MockTransport, OpenAiCompatibleProvider } from '@arkgenie/core';
import { DemoReplies } from './DemoReplies';

/** Demo 运行配置。默认 Mock，宿主只需修改这一处即可切换真实服务。 */
export class DemoConfig {
  static useMock: boolean = true;
  static baseUrl: string = 'https://api.deepseek.com/v1/chat/completions';
  static apiKey: string = '';
  static model: string = 'deepseek-chat';

  static readCard(context: common.Context, name: string): string {
    return util.TextDecoder.create('utf-8')
      .decodeToString(context.resourceManager.getRawFileContentSync('cards/' + name + '.json'));
  }

  static createTransport(context: common.Context): ChatTransport {
    if (DemoConfig.useMock || DemoConfig.apiKey.trim().length === 0) {
      const read = (name: string): string => DemoConfig.readCard(context, name);
      const replies = new DemoReplies(read('packing'), read('train'), read('route'), read('signup'),
        read('schedule'), read('journey'), {
          form: read('advanced-form'), grid: read('native-grid'), movie: read('movie'), podcast: read('podcast')
        });
      return new MockTransport(30, (request: ChatRequest) => replies.reply(request));
    }
    return new OpenAiCompatibleProvider({
      baseUrl: DemoConfig.baseUrl,
      apiKey: DemoConfig.apiKey,
      model: DemoConfig.model
    });
  }
}
