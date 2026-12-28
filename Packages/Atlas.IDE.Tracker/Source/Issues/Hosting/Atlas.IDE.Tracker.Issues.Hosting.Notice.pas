/// <summary>IAtlasNoticeView in der IDE: Einblendung über dem Hauptfenster im Thema der IDE.</summary>
/// <remarks>
/// IAtlasNoticeView in der IDE (#1271): TAtlasNoticeWindow über dem Hauptfenster im Thema der IDE, minimiert über
/// IsIconic von Anwendung und Hauptfenster.
/// - Personen zeichnet TAtlasAvatarPainter (Foto rund, sonst Initialen), solange issues.avatars an ist. Trifft ein Foto
///   ein, zeichnet sich die offene Einblendung neu; schaltet jemand die Bilder um, geht bzw. kommt der Kreis.
/// - Die Benachrichtigungszentrale hält nur das Bild aus PictureOf und zeichnet selbst. WatchPictures meldet deshalb
///   erst, wenn seit der letzten Meldung eines gezeichnet wurde: Ist ihre Liste zu, ist nichts zu erneuern.</remarks>
unit Atlas.IDE.Tracker.Issues.Hosting.Notice;

interface

uses
  System.SysUtils,
  System.Classes,
  Atlas.Text.TestSeam,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Vcl.Notifications.Notice,
  Atlas.IDE.Tracker.Issues.Contract,
  Atlas.IDE.Tracker.Issues.Contract.Notice;

type
  /// <summary>Einblendung der Issue-Meldungen in der IDE.</summary>
  TAtlasNoticeView = class(TInterfacedObject, IAtlasNoticeView)
  private
    /// <summary>Fenster der Einblendung; nil, solange keine gezeigt wurde.</summary>
    FToast: TAtlasNoticeWindow;
    /// <summary>Klick auf die Aktion der Einblendung.</summary>
    FOnAction: TProc;
    /// <summary>Person der Einblendung.</summary>
    FPerson: TAtlasTrackerUser;
    /// <summary>Anmeldung beim Zeichner der Personen für WatchPictures; nil ohne Empfänger.</summary>
    FWatch: TComponent;
    /// <summary>Empfänger aus WatchPictures.</summary>
    FOnPictures: TProc;
    /// <summary>Seit der letzten Meldung an FOnPictures wurde ein Bild aus PictureOf gezeichnet.</summary>
    FDrawn: Boolean;
    /// <summary>Personenbilder waren bei der letzten Meldung an FOnPictures eingeschaltet.</summary>
    FPicturesOn: Boolean;
    /// <summary>Fotos eingetroffen oder Personenbilder umgeschaltet: FOnPictures rufen, wenn es ihn betrifft.
    /// </summary>
    procedure PicturesChanged;
  public
    /// <summary>Schließt die Einblendung und meldet sich beim Zeichner ab.</summary>
    destructor Destroy; override;
    /// <inheritdoc/>
    procedure ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
      const AOnAction: TProc);
    /// <inheritdoc/>
    procedure CloseNotice;
    /// <inheritdoc/>
    function Minimized: Boolean;
    /// <inheritdoc/>
    function PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
    /// <inheritdoc/>
    procedure WatchPictures(const AChanged: TProc);
    /// <summary>Fenster der Einblendung (für Tests sichtbar); nil, solange keine gezeigt wurde.</summary>
    [TestSeam]
    property Toast: TAtlasNoticeWindow read FToast;
  end;

implementation

uses
  Winapi.Windows,
  System.Types,
  Vcl.Graphics,
  Vcl.Forms,
  Atlas.Vcl.Popup.Window,
  Atlas.Vcl.Theme.Service,
  Atlas.ToolsApi.Theme.Style,
  Atlas.IDE.Tracker.Issues.Hosting.Avatars;

/// <summary>Zeichnet APerson in einen fremden Gerätekontext; nil ohne Anmeldenamen und ohne Personenbilder.</summary>
function PersonPicture(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
begin
  Result := nil;
  if not TAtlasAvatarPainter.Enabled or (APerson.Login = '') then
  begin
    Exit;
  end;
  Result :=
    procedure(ADC: THandle; const AArea: TRect)
    var
      mCanvas: TCanvas;
    begin
      mCanvas := TCanvas.Create;
      try
        mCanvas.Handle := ADC;
        mCanvas.Font.Name := TAtlasUiTheme.cFontName;
        TAtlasAvatarPainter.Paint(mCanvas, AArea, APerson, TAtlasIdeStyle.Colors);
      finally
        mCanvas.Handle := 0;
        mCanvas.Free;
      end;
    end;
end;

{ TAtlasNoticeView }

destructor TAtlasNoticeView.Destroy;
begin
  WatchPictures(nil);
  CloseNotice;
  inherited;
end;

procedure TAtlasNoticeView.ShowNotice(const ATitle, AText, AAction: string; const APerson: TAtlasTrackerUser;
  const AOnAction: TProc);
var
  mArea: TRect;
  mOwner: TAtlasNoticeView;
begin
  if FToast = nil then
  begin
    // Eigene Variable: Die Einblendung gehört der Ansicht und endet mit ihr.
    mOwner := Self;
    FToast := TAtlasNoticeWindow.Create(nil);
    FToast.OnAction :=
      procedure(AIndex: Integer)
      begin
        if (AIndex = 0) and Assigned(mOwner.FOnAction) then
        begin
          mOwner.FOnAction();
        end;
      end;
    TAtlasAvatarPainter.Listen(FToast,
      procedure
      begin
        mOwner.FToast.ReplacePicture(PersonPicture(mOwner.FPerson));
      end);
  end;
  FOnAction := AOnAction;
  FPerson := APerson;
  mArea := Screen.WorkAreaRect;
  if Application.MainForm <> nil then
  begin
    mArea := Application.MainForm.BoundsRect;
  end;
  FToast.Colors := TAtlasIdeStyle.Colors;
  FToast.SetScaling(TAtlasAreaMonitor.PPI(mArea), 1, '', 10);
  // Nicht PictureOf: Das hielte die Ansicht, und die Ansicht hält die Einblendung.
  FToast.Picture := PersonPicture(APerson);
  FToast.ShowNotice(ATitle, AText, [AAction], mArea);
end;

procedure TAtlasNoticeView.CloseNotice;
begin
  FreeAndNil(FToast);
  FOnAction := nil;
end;

function TAtlasNoticeView.Minimized: Boolean;
begin
  Result := IsIconic(Application.Handle);
  if (Application.MainForm <> nil) and Application.MainForm.HandleAllocated then
  begin
    Result := Result or IsIconic(Application.MainForm.Handle);
  end;
end;

function TAtlasNoticeView.PictureOf(const APerson: TAtlasTrackerUser): TAtlasNotificationPicture;
var
  mKeep: IAtlasNoticeView;
  mOwner: TAtlasNoticeView;
  mDraw: TAtlasNotificationPicture;
begin
  Result := nil;
  mDraw := PersonPicture(APerson);
  if not Assigned(mDraw) then
  begin
    Exit;
  end;
  // Das Bild hält die Ansicht: Die Zentrale zeichnet es, solange sie den Eintrag hat.
  mKeep := Self;
  mOwner := Self;
  Result :=
    procedure(ADC: THandle; const AArea: TRect)
    begin
      if mKeep <> nil then
      begin
        mOwner.FDrawn := True;
        mDraw(ADC, AArea);
      end;
    end;
end;

procedure TAtlasNoticeView.WatchPictures(const AChanged: TProc);
begin
  FreeAndNil(FWatch);
  FOnPictures := AChanged;
  if Assigned(AChanged) then
  begin
    FDrawn := False;
    FPicturesOn := TAtlasAvatarPainter.Enabled;
    FWatch := TComponent.Create(nil);
    TAtlasAvatarPainter.Listen(FWatch, PicturesChanged);
  end;
end;

procedure TAtlasNoticeView.PicturesChanged;
var
  mChanged: TProc;
begin
  if not FDrawn and (FPicturesOn = TAtlasAvatarPainter.Enabled) then
  begin
    Exit;
  end;
  FDrawn := False;
  FPicturesOn := TAtlasAvatarPainter.Enabled;
  mChanged := FOnPictures;
  if Assigned(mChanged) then
  begin
    mChanged();
  end;
end;

end.
