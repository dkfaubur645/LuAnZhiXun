import { router, promptAction } from '@kit.ArkUI';
import { BusinessError } from '@kit.BasicServicesKit';
import { imageUrl, reportIssue } from '../common/ApiClient';
import { RoadIssue } from '../model/Types';

interface ReportParams {
  recordId: string;
  imageUrl: string;
  title: string;
}

@Entry
@Component
struct ReportPage {
  @State title: string = '';
  @State description: string = '';
  @State location: string = '';
  @State recordId: string = '';
  @State imagePath: string = '';
  @State loading: boolean = false;

  aboutToAppear(): void {
    const p = router.getParams() as ReportParams;
    if (p !== null && p !== undefined) {
      this.recordId = p.recordId !== undefined ? p.recordId : '';
      this.imagePath = p.imageUrl !== undefined ? p.imageUrl : '';
      this.title = p.title !== undefined ? p.title : '';
    }
  }

  async submit(): Promise<void> {
    if (this.title.trim().length < 2) {
      promptAction.showToast({ message: '请填写问题标题', duration: 2000 });
      return;
    }
    this.loading = true;
    try {
      const issue: RoadIssue = await reportIssue(this.recordId, this.title.trim(),
        this.description.trim(), this.location.trim());
      promptAction.showToast({ message: '上报成功，问题 #' + issue.id.toString(), duration: 2500 });
      router.back();
    } catch (e) {
      const err = e as BusinessError;
      promptAction.showToast({ message: err.message, duration: 2500 });
    }
    this.loading = false;
  }

  @Builder
  label(text: string) {
    Text(text)
      .fontSize(13)
      .fontColor('#5A6472')
      .width('100%')
      .margin({ top: 14, bottom: 6 })
  }

  build() {
    Column() {
      Row() {
        Text('‹ 返回')
          .fontSize(12)
          .fontColor('#7FD8E7')
          .onClick(() => { router.back(); })
        Blank()
        Text('上报道路问题')
          .fontSize(16)
          .fontWeight(FontWeight.Bold)
          .fontColor('#F3FAFF')
        Blank()
        Text('  ')
          .fontSize(14)
      }
      .width('100%')
      .height(52)
      .padding({ left: 16, right: 16 })
      .backgroundColor('#0A1D31')

      Scroll() {
        Column() {
          if (this.imagePath.length > 0) {
            Image(imageUrl(this.imagePath))
              .width('100%')
              .height(180)
              .borderRadius(16)
              .objectFit(ImageFit.Cover)
          }
          Text('问题信息')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor('#1B344A')
            .width('100%')
            .margin({ top: 16, bottom: 2 })

          this.label('问题标题')
          TextInput({ placeholder: '如：XX 路口出现坑洞', text: this.title })
            .height(46)
            .backgroundColor('#F4F8FC')
            .borderRadius(11)
            .border({ width: 1, color: '#E3ECF4' })
            .fontSize(14)
            .onChange((v: string) => { this.title = v; })

          this.label('位置描述')
          TextInput({ placeholder: '如：中山路与人民路交叉口东 50 米', text: this.location })
            .height(46)
            .backgroundColor('#F4F8FC')
            .borderRadius(11)
            .border({ width: 1, color: '#E3ECF4' })
            .fontSize(14)
            .onChange((v: string) => { this.location = v; })

          this.label('详细说明')
          TextArea({ placeholder: '补充病害范围、对通行的影响等', text: this.description })
            .height(110)
            .backgroundColor('#F4F8FC')
            .borderRadius(11)
            .border({ width: 1, color: '#E3ECF4' })
            .fontSize(14)
            .onChange((v: string) => { this.description = v; })

          if (this.recordId.length > 0) {
            Text('已关联检测记录 #' + this.recordId.toString() + '，评估时将使用该记录的检测结果')
              .fontSize(11)
              .fontColor('#7A8798')
              .width('100%')
              .margin({ top: 10 })
          }

          Button(this.loading ? '提交中…' : '提交上报')
            .width('100%')
            .height(48)
            .margin({ top: 24 })
            .backgroundColor('#0D93C5')
            .borderRadius(12)
            .fontSize(15)
            .fontWeight(FontWeight.Medium)
            .enabled(!this.loading)
            .onClick(() => { this.submit(); })

          Text('提交后由管理员进行风险评估与派单，可在「我的」页查看进度')
            .fontSize(11)
            .fontColor('#9AA6B4')
            .width('100%')
            .textAlign(TextAlign.Center)
            .margin({ top: 12, bottom: 30 })
        }
        .width('100%')
        .padding(17)
        .margin({ top: 14 })
        .backgroundColor(Color.White)
        .borderRadius(18)
        .border({ width: 1, color: '#E7EFF6' })
        .shadow({ radius: 18, color: '#100B2942', offsetY: 6 })
      }
      .layoutWeight(1)
      .scrollBar(BarState.Off)
    }
    .width('100%')
    .height('100%')
    .backgroundColor('#F1F5FA')
  }
}
