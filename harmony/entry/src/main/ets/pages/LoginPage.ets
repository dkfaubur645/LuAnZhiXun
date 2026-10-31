import { router, promptAction } from '@kit.ArkUI';
import { isLoggedIn, login } from '../common/ApiClient';
import { LoginData } from '../model/Types';
import { BusinessError } from '@kit.BasicServicesKit';

@Entry
@Component
struct LoginPage {
  @State username: string = 'repairer';
  @State password: string = 'Luan2026';
  @State loading: boolean = false;

  aboutToAppear(): void {
    if (isLoggedIn()) {
      router.replaceUrl({ url: 'pages/Index' });
    }
  }

  private toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 2500 });
  }

  async doSubmit(): Promise<void> {
    if (this.username.trim().length < 3) {
      this.toast('用户名至少 3 位');
      return;
    }
    if (this.password.length < 6) {
      this.toast('密码至少 6 位');
      return;
    }
    this.loading = true;
    try {
      const data: LoginData = await login(this.username.trim(), this.password);
      this.toast('欢迎，' + data.nickname);
      router.replaceUrl({ url: 'pages/Index' });
    } catch (e) {
      const err = e as BusinessError;
      this.toast(err.message);
    }
    this.loading = false;
  }

  @Builder
  feature(text: string, color: string) {
    Text(text)
      .fontSize(10)
      .fontColor(color)
      .padding({ left: 9, right: 9, top: 5, bottom: 5 })
      .borderRadius(12)
      .backgroundColor('#12FFFFFF')
      .border({ width: 1, color: '#20FFFFFF' })
  }

  @Builder
  fieldLabel(text: string) {
    Text(text)
      .fontSize(11)
      .fontWeight(FontWeight.Medium)
      .fontColor('#62758A')
      .margin({ top: 14, bottom: 7 })
      .width('100%')
  }

  build() {
    Column() {
      Scroll() {
        Column() {
          Row()
            .width(120)
            .height(120)
            .borderRadius(60)
            .backgroundColor('#0A1C30')
            .position({ x: 260, y: 28 })
            .opacity(0.45)
          Row()
            .width(180)
            .height(180)
            .borderRadius(90)
            .border({ width: 1, color: '#173A5B' })
            .position({ x: -86, y: 210 })
            .opacity(0.7)

          Column({ space: 8 }) {
            Row({ space: 7 }) {
              Row().width(20).height(1).backgroundColor('#35D9E9')
              Text('AI + HARMONYOS')
                .fontSize(9)
                .fontColor('#67B6C8')
                .fontWeight(FontWeight.Bold)
                .letterSpacing(1.4)
            }

            Image($r('app.media.app_icon'))
              .width(92)
              .height(92)
              .borderRadius(25)
              .objectFit(ImageFit.Cover)
              .border({ width: 1, color: '#4AFFFFFF' })
              .shadow({ radius: 28, color: '#6612C5E8', offsetY: 10 })
              .margin({ top: 16 })

            Text('路安智巡')
              .fontSize(30)
              .fontWeight(FontWeight.Bold)
              .fontColor('#F4FBFF')
              .letterSpacing(2)
              .margin({ top: 6 })

            Text('可感知 · 可研判 · 可闭环')
              .fontSize(13)
              .fontColor('#78B6C8')

            Row({ space: 6 }) {
              this.feature('视觉识别', '#6CE5EF')
              this.feature('AI 复核', '#9FA9FF')
              this.feature('治理闭环', '#6BE1BE')
            }
            .margin({ top: 8 })
          }
          .width('100%')
          .alignItems(HorizontalAlign.Center)
          .margin({ top: 36 })

          Column() {
            Row() {
              Text('进入控制中心')
                .fontSize(21)
                .fontWeight(FontWeight.Bold)
                .fontColor('#102338')
              Blank()
              Row({ space: 5 }) {
                Row().width(6).height(6).borderRadius(3).backgroundColor('#24CFA1')
                Text('安全接入')
                  .fontSize(9)
                  .fontColor('#27886D')
              }
            }
            .width('100%')

            Text('管理道路风险、检测结果与处置工单')
              .fontSize(11)
              .fontColor('#8A9BAD')
              .width('100%')
              .margin({ top: 6 })

            this.fieldLabel('管理员 / 处置人员账号')
            TextInput({ placeholder: '请输入用户名', text: this.username })
              .height(48)
              .backgroundColor('#F3F7FB')
              .borderRadius(11)
              .border({ width: 1, color: '#E1EAF2' })
              .fontSize(14)
              .onChange((v: string) => { this.username = v; })

            this.fieldLabel('访问密码')
            TextInput({ placeholder: '请输入密码', text: this.password })
              .type(InputType.Password)
              .height(48)
              .backgroundColor('#F3F7FB')
              .borderRadius(11)
              .border({ width: 1, color: '#E1EAF2' })
              .fontSize(14)
              .onChange((v: string) => { this.password = v; })

            Button(this.loading ? '正在连接…' : '登录控制中心')
              .width('100%')
              .height(48)
              .margin({ top: 24 })
              .backgroundColor('#128FE8')
              .fontColor(Color.White)
              .borderRadius(11)
              .fontSize(15)
              .fontWeight(FontWeight.Medium)
              .enabled(!this.loading)
              .onClick(() => { this.doSubmit(); })
          }
          .width('100%')
          .padding(20)
          .backgroundColor('#FDFEFF')
          .borderRadius(20)
          .shadow({ radius: 30, color: '#5500142A', offsetY: 16 })
          .margin({ top: 24 })

          Text('演示账号：repairer 或 admin · 密码 Luan2026')
            .fontSize(10)
            .fontColor('#607C91')
            .textAlign(TextAlign.Center)
            .margin({ top: 17, bottom: 28 })
        }
        .width('100%')
        .padding({ left: 20, right: 20 })
        .constraintSize({ minHeight: '100%' })
      }
      .scrollBar(BarState.Off)
      .layoutWeight(1)
    }
    .width('100%')
    .height('100%')
    .linearGradient({
      angle: 145,
      colors: [['#06111F', 0.0], ['#0A1D31', 0.55], ['#0B2538', 1.0]]
    })
  }
}
