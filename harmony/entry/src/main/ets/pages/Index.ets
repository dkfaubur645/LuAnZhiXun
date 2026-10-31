import { DetectView } from '../view/DetectView';
import { HistoryView } from '../view/HistoryView';
import { OrderView } from '../view/OrderView';
import { MineView } from '../view/MineView';
import { AdminDashboardView } from '../view/AdminDashboardView';
import { AdminIssuesView } from '../view/AdminIssuesView';
import { AdminManageView } from '../view/AdminManageView';
import { isLoggedIn, me, Session } from '../common/ApiClient';
import { router } from '@kit.ArkUI';

@Entry
@Component
struct Index {
  @State current: number = 0;
  @State tick: number = 0;
  @State role: string = '';
  @State roleReady: boolean = false;
  private titles: string[] = ['智能病害检测', '巡检历史', '处置工单', '个人中心'];
  private adminTitles: string[] = ['运行总览', '风险审核', '工单处置', '检测记录', '管理中心'];

  aboutToAppear(): void {
    if (!isLoggedIn()) {
      router.replaceUrl({ url: 'pages/LoginPage' });
    } else {
      this.loadRole();
    }
  }

  async loadRole(): Promise<void> {
    try {
      if (Session.user !== null && Session.user !== undefined) {
        this.role = Session.user.role;
      } else {
        const user = await me();
        this.role = user.role;
      }
    } catch (e) {
      this.role = 'repairer';
    }
    this.roleReady = true;
  }

  private isAdmin(): boolean {
    return this.role === 'admin';
  }

  private titleText(): string {
    return this.isAdmin() ? this.adminTitles[this.current] : this.titles[this.current];
  }

  @Builder
  barItem(symbol: string, title: string, index: number) {
    Column({ space: 2 }) {
      Text(symbol)
        .fontSize(18)
        .fontColor(this.current === index ? '#0A9FC3' : '#7890A5')
        .fontWeight(FontWeight.Bold)
      Text(title)
        .fontSize(11)
        .fontColor(this.current === index ? '#0A7E9B' : '#7B8EA1')
        .fontWeight(this.current === index ? FontWeight.Bold : FontWeight.Medium)
      Row()
        .width(this.current === index ? 18 : 0)
        .height(2)
        .borderRadius(1)
        .backgroundColor('#18C5E8')
    }
    .width('100%')
    .height(58)
    .justifyContent(FlexAlign.Center)
    .backgroundColor(this.current === index ? '#EEF9FD' : Color.Transparent)
    .borderRadius(13)
  }

  build() {
    Column() {
      Row() {
        Image($r('app.media.app_icon'))
          .width(42)
          .height(42)
          .borderRadius(13)
          .objectFit(ImageFit.Cover)
          .border({ width: 1, color: '#3BFFFFFF' })

        Column({ space: 3 }) {
          Row({ space: 7 }) {
            Text('路安智巡')
              .fontSize(19)
              .fontWeight(FontWeight.Bold)
              .fontColor('#F4FBFF')
              .letterSpacing(1)
            Text('AI')
              .fontSize(8)
              .fontWeight(FontWeight.Bold)
              .fontColor('#54E2ED')
              .backgroundColor('#2419C6E8')
              .padding({ left: 5, right: 5, top: 2, bottom: 2 })
              .borderRadius(5)
            if (this.isAdmin()) {
              Text('ADMIN')
                .fontSize(7)
                .fontWeight(FontWeight.Bold)
                .fontColor('#B7C8FF')
                .backgroundColor('#222F5AA8')
                .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                .borderRadius(5)
            }
          }
          Text(this.titleText())
            .fontSize(11)
            .fontColor('#7FA0B8')
        }
        .alignItems(HorizontalAlign.Start)
        .margin({ left: 11 })
        .layoutWeight(1)

        Row({ space: 5 }) {
          Row().width(6).height(6).borderRadius(3).backgroundColor('#2EE0AA')
          Text('在线')
            .fontSize(10)
            .fontColor('#8EDCC5')
        }
        .padding({ left: 8, right: 8, top: 5, bottom: 5 })
        .borderRadius(12)
        .backgroundColor('#1210A17A')
      }
      .width('100%')
      .padding({ left: 18, right: 18, top: 16, bottom: 15 })
      .linearGradient({
        angle: 120,
        colors: [['#071426', 0.0], ['#0B2138', 0.62], ['#102C45', 1.0]]
      })

      if (this.roleReady) {
        Tabs({ barPosition: BarPosition.End, index: this.current }) {
          if (this.isAdmin()) {
            TabContent() { AdminDashboardView({ tick: this.tick }) }
              .tabBar(this.barItem('◉', '总览', 0))
            TabContent() { AdminIssuesView({ tick: this.tick }) }
              .tabBar(this.barItem('!', '风险', 1))
            TabContent() { OrderView({ tick: this.tick }) }
              .tabBar(this.barItem('◇', '工单', 2))
            TabContent() { HistoryView({ tick: this.tick, adminMode: true }) }
              .tabBar(this.barItem('≡', '记录', 3))
            TabContent() { AdminManageView({ tick: this.tick }) }
              .tabBar(this.barItem('⚙', '管理', 4))
          } else {
            TabContent() {
              Scroll() {
                DetectView()
              }
              .scrollBar(BarState.Off)
              .width('100%')
              .height('100%')
            }
            .tabBar(this.barItem('⌖', '检测', 0))

            TabContent() {
              HistoryView({ tick: this.tick })
            }
            .tabBar(this.barItem('≡', '历史', 1))

            TabContent() {
              OrderView({ tick: this.tick })
            }
            .tabBar(this.barItem('◇', '工单', 2))

            TabContent() {
              MineView({ tick: this.tick })
            }
            .tabBar(this.barItem('◎', '我的', 3))
          }
        }
        .barHeight(66)
        .barMode(BarMode.Fixed)
        .barBackgroundColor('#F8FBFE')
        .scrollable(false)
        .animationDuration(220)
        .onChange((index: number) => {
          this.current = index;
          this.tick = this.tick + 1;
        })
        .layoutWeight(1)
      } else {
        Column() {
          Text('正在加载管理权限…')
            .fontSize(11)
            .fontColor('#7890A5')
        }
        .width('100%')
        .layoutWeight(1)
        .justifyContent(FlexAlign.Center)
      }
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F5FA')
  }
}
