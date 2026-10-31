import { router, promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { clearToken, issueDetail, me, myIssues } from '../common/ApiClient';
import { RoadIssue, UserInfo, issueStatusLabel, riskLabel } from '../model/Types';

@Component
export struct MineView {
  @Prop @Watch('onTick') tick: number = 0;
  @State user: UserInfo | null = null;
  @State issues: RoadIssue[] = [];
  @State riskTexts: string[] = [];

  aboutToAppear(): void {
    this.load();
  }

  onTick(): void {
    this.load();
  }

  async load(): Promise<void> {
    try {
      this.user = await me();
      const page = await myIssues();
      this.issues = page.records;
      const texts: string[] = [];
      for (let i = 0; i < page.records.length; i++) {
        const it: RoadIssue = page.records[i];
        if (it.status !== 'open') {
          try {
            const detail = await issueDetail(it.id);
            texts.push(detail.assessment !== null ? ('风险 ' + riskLabel(detail.assessment.level)) : '已评估');
          } catch (e) {
            texts.push('已评估');
          }
        } else {
          texts.push('待评估');
        }
      }
      this.riskTexts = texts;
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2000 });
    }
  }

  private roleText(r: string): string {
    if (r === 'admin') return '管理员';
    if (r === 'repairer') return '处置人员';
    return '普通用户';
  }

  build() {
    Scroll() {
      Column() {
        Row() {
          Image($r('app.media.app_icon'))
            .width(58)
            .height(58)
            .borderRadius(17)
            .objectFit(ImageFit.Cover)
            .border({ width: 1, color: '#3DFFFFFF' })

          Column({ space: 5 }) {
            Text(this.user !== null ? (this.user as UserInfo).nickname : '加载中…')
              .fontSize(18)
              .fontWeight(FontWeight.Bold)
              .fontColor('#F3FAFF')
            Text(this.user !== null ? ('@' + (this.user as UserInfo).username + ' · ' + this.roleText((this.user as UserInfo).role)) : '')
              .fontSize(10)
              .fontColor('#7FA2BB')
          }
          .alignItems(HorizontalAlign.Start)
          .margin({ left: 13 })
          .layoutWeight(1)

          Text('AI 巡检员')
            .fontSize(9)
            .fontColor('#6FE0EE')
            .padding({ left: 8, right: 8, top: 4, bottom: 4 })
            .backgroundColor('#1719C6E8')
            .borderRadius(9)
        }
        .width('100%')
        .padding(18)
        .borderRadius(18)
        .linearGradient({
          angle: 125,
          colors: [['#08182A', 0.0], ['#0E2942', 0.65], ['#12384F', 1.0]]
        })
        .shadow({ radius: 20, color: '#180B2035', offsetY: 7 })

        Row() {
          Column() {
            Text(this.issues.length.toString())
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#18334B')
            Text('我的上报')
              .fontSize(10)
              .fontColor('#8A9DAD')
              .margin({ top: 2 })
          }
          .layoutWeight(1)

          Column() {
            Text(this.issues.filter((i: RoadIssue) => i.status === 'closed').length.toString())
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#15966D')
            Text('已闭环')
              .fontSize(10)
              .fontColor('#8A9DAD')
              .margin({ top: 2 })
          }
          .layoutWeight(1)

          Column() {
            Text(this.issues.filter((i: RoadIssue) => i.status !== 'closed').length.toString())
              .fontSize(20)
              .fontWeight(FontWeight.Bold)
              .fontColor('#DB7A14')
            Text('处理中')
              .fontSize(10)
              .fontColor('#8A9DAD')
              .margin({ top: 2 })
          }
          .layoutWeight(1)
        }
        .width('100%')
        .padding(17)
        .backgroundColor(Color.White)
        .borderRadius(17)
        .border({ width: 1, color: '#E7EFF6' })
        .shadow({ radius: 16, color: '#0D173A56', offsetY: 5 })
        .margin({ top: 13 })

        Column() {
          Text('我的上报记录')
            .fontSize(14)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1B344A')
            .width('100%')

          if (this.issues.length === 0) {
            Text('还没有上报过问题')
              .fontSize(12)
              .fontColor('#93A1B0')
              .width('100%')
              .margin({ top: 12 })
          }

          ForEach(this.issues, (i: RoadIssue, index: number) => {
            Row() {
              Column() {
                Text(i.title)
                  .fontSize(13)
                  .fontColor('#12202E')
                Text((i.location !== null && i.location !== undefined && i.location.length > 0 ? i.location : '未填写位置') +
                  ' · ' + issueStatusLabel(i.status))
                  .fontSize(11)
                  .fontColor('#8A97A6')
                  .margin({ top: 3 })
              }
              .alignItems(HorizontalAlign.Start)
              .layoutWeight(1)

              Text(index < this.riskTexts.length ? this.riskTexts[index] : '')
                .fontSize(11)
                .fontColor('#1565C0')
            }
            .width('100%')
            .padding({ top: 10, bottom: 10 })
            .border({ width: { bottom: 0.5 }, color: '#EDF1F6' })
          }, (i: RoadIssue) => i.id.toString())
        }
        .width('100%')
        .padding(17)
        .backgroundColor(Color.White)
        .borderRadius(17)
        .border({ width: 1, color: '#E7EFF6' })
        .shadow({ radius: 16, color: '#0D173A56', offsetY: 5 })
        .margin({ top: 13 })

        Button('退出登录')
          .width('100%')
          .height(46)
          .margin({ top: 18, bottom: 30 })
          .backgroundColor('#FDECEC')
          .fontColor('#C62828')
          .borderRadius(12)
          .fontSize(15)
          .onClick(() => {
            clearToken();
            router.replaceUrl({ url: 'pages/LoginPage' });
          })
      }
      .width('100%')
      .padding(16)
    }
    .scrollBar(BarState.Off)
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F5FA')
  }
}
