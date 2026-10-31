import { router, promptAction } from '@kit.ArkUI';
import { common } from '@kit.AbilityKit';
import { photoAccessHelper } from '@kit.MediaLibraryKit';
import { cameraPicker, camera } from '@kit.CameraKit';
import { BusinessError } from '@kit.BasicServicesKit';
import { detect, detectDetail, imageUrl, isLoggedIn } from '../common/ApiClient';
import { DetectionDetail, DetectionRecord, classLabel, riskColor, riskLabel } from '../model/Types';

@Component
export struct DetectView {
  @State localUri: string = '';
  @State previewUri: string = '';
  @State loading: boolean = false;
  @State record: DetectionRecord | null = null;
  @State details: DetectionDetail[] = [];
  @State imgW: number = 1;
  @State imgH: number = 1;
  @State errMsg: string = '';

  private toast(msg: string): void {
    promptAction.showToast({ message: msg, duration: 2500 });
  }

  async pickPhoto(): Promise<void> {
    try {
      const picker = new photoAccessHelper.PhotoViewPicker();
      const opts: photoAccessHelper.PhotoSelectOptions = {
        MIMEType: photoAccessHelper.PhotoViewMIMETypes.IMAGE_TYPE,
        maxSelectNumber: 1
      };
      const res = await picker.select(opts);
      if (res.photoUris.length > 0) {
        this.localUri = res.photoUris[0];
        this.previewUri = this.localUri;
        this.record = null;
        this.details = [];
        this.errMsg = '';
      }
    } catch (e) {
      const err = e as BusinessError;
      this.toast('选择图片失败：' + err.message);
    }
  }

  async takePhoto(): Promise<void> {
    try {
      const ctx = getContext(this) as common.UIAbilityContext;
      const profile: cameraPicker.PickerProfile = {
        cameraPosition: camera.CameraPosition.CAMERA_POSITION_BACK
      };
      const res = await cameraPicker.pick(ctx, [cameraPicker.PickerMediaType.PHOTO], profile);
      if (res.resultCode === 0 && res.resultUri.length > 0) {
        this.localUri = res.resultUri;
        this.previewUri = this.localUri;
        this.record = null;
        this.details = [];
        this.errMsg = '';
      }
    } catch (e) {
      const err = e as BusinessError;
      this.toast('拍照失败：' + err.message + '（需授予相机权限）');
    }
  }

  async runDetect(): Promise<void> {
    if (!isLoggedIn()) {
      this.toast('请先登录');
      return;
    }
    if (this.localUri.length === 0) {
      this.toast('请先选择或拍摄一张道路图片');
      return;
    }
    this.loading = true;
    this.errMsg = '';
    try {
      const rec: DetectionRecord = await detect(this.localUri);
      this.record = rec;
      this.details = [];
      this.previewUri = imageUrl(rec.imageUrl);
      await this.loadDetails(rec.id);
    } catch (e) {
      const err = e as BusinessError;
      this.errMsg = err.message;
      this.toast(err.message);
    }
    this.loading = false;
  }

  async loadDetails(id: string): Promise<void> {
    try {
      const data = await detectDetail(id);
      this.details = data.details;
      const w: number = this.details.length > 0 ? this.details[0].imageWidth : 600;
      const h: number = this.details.length > 0 ? this.details[0].imageHeight : 600;
      this.imgW = w !== null && w !== undefined && w > 0 ? w : 600;
      this.imgH = h !== null && h !== undefined && h > 0 ? h : 600;
    } catch (e) {
      const err = e as BusinessError;
      this.toast('读取结果详情失败：' + err.message);
    }
  }

  private pct(v: number, total: number): string {
    const p: number = total > 0 ? (v / total) * 100 : 0;
    return p.toFixed(2) + '%';
  }

  build() {
    Column({ space: 14 }) {
      Column() {
        Row() {
          Column({ space: 4 }) {
            Row({ space: 7 }) {
              Text('AI 视觉检测')
                .fontSize(18)
                .fontWeight(FontWeight.Bold)
                .fontColor('#132A40')
              Text('LIVE')
                .fontSize(8)
                .fontWeight(FontWeight.Bold)
                .fontColor('#0B8E70')
                .backgroundColor('#E5F8F1')
                .padding({ left: 6, right: 6, top: 2, bottom: 2 })
                .borderRadius(6)
            }
            Text('道路病害智能识别')
              .fontSize(11)
              .fontColor('#7F92A5')
          }
          .alignItems(HorizontalAlign.Start)
          .layoutWeight(1)
          Row()
            .width(38)
            .height(38)
            .borderRadius(11)
            .backgroundColor('#E9F8FC')
            .border({ width: 1, color: '#CEEFF7' })
        }
        .width('100%')

      }
      .width('100%')
      .padding(16)
      .backgroundColor('#FFFFFF')
      .borderRadius(18)
      .shadow({ radius: 22, color: '#120B2942', offsetY: 8 })

      Column() {
        Row() {
          Row({ space: 7 }) {
            Row().width(6).height(6).borderRadius(3).backgroundColor('#19BBD7')
            Text('实时取景')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor('#3B536A')
          }
          Blank()
          Text(this.previewUri.length > 0 ? '画面已载入' : '等待图像')
            .fontSize(10)
            .fontColor('#91A2B2')
        }
        .width('100%')

        Stack() {
          if (this.previewUri.length > 0) {
            Image(this.previewUri)
              .width('100%')
              .height('100%')
              .objectFit(ImageFit.Fill)

            if (this.details.length > 0) {
              ForEach(this.details, (d: DetectionDetail) => {
                Column() {
                  Text(classLabel(d.className))
                    .fontSize(9)
                    .fontColor(Color.White)
                    .backgroundColor('#D90C7EA6')
                    .padding({ left: 5, right: 5, top: 2, bottom: 2 })
                    .borderRadius(4)
                }
                .position({
                  x: this.pct(d.boxX1, this.imgW),
                  y: this.pct(d.boxY1, this.imgH)
                })
                .width(this.pct(d.boxX2 - d.boxX1, this.imgW))
                .height(this.pct(d.boxY2 - d.boxY1, this.imgH))
                .border({ width: 2, color: '#24D8EB' })
                .borderRadius(4)
              }, (d: DetectionDetail, index: number) => d.id.toString() + '_' + index.toString())
            }
          } else {
            Column({ space: 9 }) {
              Stack({ alignContent: Alignment.Center }) {
                Row()
                  .width(58)
                  .height(58)
                  .borderRadius(18)
                  .backgroundColor('#E7F7FB')
                  .border({ width: 1, color: '#CDEFF6' })
                Text('＋')
                  .fontSize(27)
                  .fontColor('#3FAFC9')
                  .translate({ y: -2 })
              }
              .width(58)
              .height(58)
              Text('选择或拍摄道路画面')
                .fontSize(13)
                .fontWeight(FontWeight.Medium)
                .fontColor('#5A7084')
              Text('支持现场病害识别与检测框展示')
                .fontSize(10)
                .fontColor('#97A8B8')
            }
            .width('100%')
            .height('100%')
            .justifyContent(FlexAlign.Center)
            .backgroundColor('#F6FAFD')
          }
        }
        .width('100%')
        .aspectRatio(this.details.length > 0 ? this.imgW / this.imgH : 1.25)
        .margin({ top: 10 })
        .borderRadius(14)
        .clip(true)
        .backgroundColor('#F2F7FB')
      }
      .width('100%')
      .padding(12)
      .backgroundColor('#FFFFFF')
      .borderRadius(18)
      .shadow({ radius: 22, color: '#100B2942', offsetY: 8 })

      Row({ space: 9 }) {
        Button('相册选图')
          .layoutWeight(1)
          .height(44)
          .backgroundColor('#EFF5FB')
          .fontColor('#23445F')
          .borderRadius(11)
          .fontSize(13)
          .onClick(() => { this.pickPhoto(); })
        Button('现场拍照')
          .layoutWeight(1)
          .height(44)
          .backgroundColor('#E8F8FC')
          .fontColor('#0C8EAD')
          .borderRadius(11)
          .fontSize(13)
          .onClick(() => { this.takePhoto(); })
      }
      .width('100%')

      Button(this.loading ? 'AI 正在推理…' : '开始智能检测')
        .width('100%')
        .height(50)
        .backgroundColor('#0E93D0')
        .fontColor(Color.White)
        .borderRadius(13)
        .fontSize(15)
        .fontWeight(FontWeight.Medium)
        .enabled(!this.loading)
        .shadow({ radius: 16, color: '#33157FC4', offsetY: 5 })
        .onClick(() => { this.runDetect(); })

      if (this.errMsg.length > 0) {
        Row({ space: 7 }) {
          Text('!')
            .fontSize(11)
            .fontColor('#C23D4D')
          Text(this.errMsg)
            .fontSize(11)
            .fontColor('#C23D4D')
            .layoutWeight(1)
        }
        .width('100%')
        .padding(10)
        .backgroundColor('#FFF0F2')
        .borderRadius(9)
      }

      if (this.record !== null) {
        this.resultCard(this.record as DetectionRecord)
      }
    }
    .width('100%')
    .padding({ left: 16, right: 16, top: 16, bottom: 20 })
    .backgroundColor('#F1F5FA')
  }

  @Builder
  resultCard(rec: DetectionRecord) {
    Column() {
      Row() {
        Column({ space: 3 }) {
          Text('双检研判结果')
            .fontSize(15)
            .fontWeight(FontWeight.Bold)
            .fontColor('#F2FAFF')
          Text('记录 #' + rec.id.toString())
            .fontSize(9)
            .fontColor('#7899B2')
        }
        .alignItems(HorizontalAlign.Start)
        Blank()
        Text(riskLabel(rec.riskLevel) + '风险')
          .fontSize(10)
          .fontColor(Color.White)
          .backgroundColor(riskColor(rec.riskLevel))
          .padding({ left: 8, right: 8, top: 3, bottom: 3 })
          .borderRadius(10)
      }
      .width('100%')
      .padding({ left: 13, right: 13, top: 12, bottom: 10 })
      .backgroundColor('#0A2035')

      Row() {
        Text(rec.modelName)
          .fontSize(10)
          .fontColor('#6B8194')
        Blank()
        Text(rec.simulated ? '模拟标记' : '真实模型')
          .fontSize(9)
          .fontColor(rec.simulated ? '#B26A00' : '#2E7D32')
          .backgroundColor(rec.simulated ? '#FFF4E0' : '#E8F5E9')
          .padding({ left: 6, right: 6, top: 2, bottom: 2 })
          .borderRadius(6)
      }
      .width('100%')
      .padding({ left: 13, right: 13, top: 9, bottom: 9 })
      .backgroundColor('#F7FAFD')

      if (this.details.length === 0) {
        Row({ space: 8 }) {
          Row().width(8).height(8).borderRadius(4).backgroundColor('#25C69D')
          Text('本帧未检出异常目标')
            .fontSize(12)
            .fontColor('#4C6578')
        }
        .width('100%')
        .padding(14)
      } else {
        ForEach(this.details, (d: DetectionDetail, i: number) => {
          Row() {
            Row({ space: 7 }) {
              Text((i + 1).toString().padStart(2, '0'))
                .fontSize(9)
                .fontColor('#1A9DBD')
                .fontWeight(FontWeight.Bold)
              Text(classLabel(d.className))
                .fontSize(12)
                .fontColor('#334B61')
            }
            .layoutWeight(1)
            Text(d.className)
              .fontSize(10)
              .fontColor('#8A9BAB')
              .margin({ right: 10 })
            Text((d.confidence * 100).toFixed(1) + '%')
              .fontSize(12)
              .fontWeight(FontWeight.Medium)
              .fontColor(d.confidence >= 0.7 ? '#168B66' : '#DB7A14')
          }
          .width('100%')
          .padding({ left: 13, right: 13, top: 9, bottom: 9 })
          .border({ width: { bottom: 0.5 }, color: '#EDF2F7' })
        }, (d: DetectionDetail, index: number) => 'd' + index.toString())
      }

      Text('模型 ' + rec.modelName + ' · 版本 ' + rec.modelVersion + ' · 请求 ' + rec.requestId)
        .fontSize(9)
        .fontColor('#9AA9B7')
        .width('100%')
        .padding({ left: 13, right: 13, bottom: 9 })

      Row() {
        Button('查看双检证据')
          .layoutWeight(1)
          .height(42)
          .backgroundColor('#E7F7FB')
          .fontColor('#0B8CAF')
          .borderRadius(11)
          .fontSize(13)
          .onClick(() => {
            router.pushUrl({
              url: 'pages/ImageViewer',
              params: {
                recordId: rec.id,
                imagePath: rec.imageUrl,
                title: 'AI 双检证据'
              }
            });
          })
        Button('上报该问题')
          .layoutWeight(1)
          .height(42)
          .backgroundColor('#0D93C5')
          .borderRadius(11)
          .fontSize(13)
          .margin({ left: 9 })
          .onClick(() => {
            router.pushUrl({
              url: 'pages/ReportPage',
              params: {
                recordId: rec.id,
                imageUrl: rec.imageUrl,
                title: this.details.length > 0 ? (classLabel(this.details[0].className) + '（' + this.details[0].className + '）') : '道路异常'
              }
            });
          })
      }
      .width('100%')
      .padding({ left: 13, right: 13, bottom: 13 })
    }
    .width('100%')
    .backgroundColor(Color.White)
    .borderRadius(18)
    .clip(true)
    .shadow({ radius: 22, color: '#140B2942', offsetY: 8 })
  }
}
