/// <summary>Hinweis unten rechts, wenn Atlas in den Änderungen vor dem Commit etwas findet (#2585).</summary>
/// <remarks>
/// Nicht modal, mit „Anzeigen“; der Commit-Dialog bleibt bedienbar. Den Eintrag bekommt die Benachrichtigungszentrale
/// (nur Text, Quelle changesCheck); eingeblendet wird der Hinweis nur im Verhalten „einblenden“, und erst, wenn die IDE
/// vorn liegt. Die Antwort liegt allein im Hinweis, der diesem Objekt gehört: Nach dem Abmelden des Moduls erreicht ihn
/// nichts mehr (ADR 0017, Regel 3).</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Notice;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Notifications.Notice;

type
  /// <summary>Was der Hinweis von außen braucht.</summary>
  TAtlasChangesCheckNoticeServices = record
    /// <summary>Jetzige Farben der IDE.</summary>
    Colors: TFunc<TAtlasColors>;
    /// <summary>Liegt die IDE vorn?</summary>
    Active: TFunc<Boolean>;
    /// <summary>Antwort „Anzeigen“.</summary>
    Show: TProc;
  end;

  /// <summary>Hinweis auf Befunde vor dem Commit. Nur im Hauptthread.</summary>
  TAtlasChangesCheckNotice = class
  private
    FServices: TAtlasChangesCheckNoticeServices;
    FToast: TAtlasNoticeWindow;
    /// <summary>Text, der noch nicht zu sehen war; '' ohne.</summary>
    FWaiting: string;
  public
    /// <summary>Hinweis mit den Zugängen AServices; noch nicht zu sehen.</summary>
    constructor Create(const AServices: TAtlasChangesCheckNoticeServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Meldet AText; AHasErrors macht aus der Warnung einen Fehler.</summary>
    procedure Notify(const AText: string; AHasErrors: Boolean);
    /// <summary>Blendet einen wartenden Hinweis ein, wenn die IDE jetzt vorn liegt.</summary>
    procedure ShowWaiting;
    /// <summary>Nimmt den Hinweis weg, ohne zu antworten.</summary>
    procedure Dismiss;
    /// <summary>Fenster des Hinweises; nil, solange keiner eingeblendet wurde.</summary>
    property Toast: TAtlasNoticeWindow read FToast;
  end;

implementation

uses
  System.Types,
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.Vcl.Popup.Area,
  Atlas.Vcl.Popup.Window,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

const
  /// <summary>Schriftgröße des Hinweises in Punkt.</summary>
  cFontSize = 10;

{ TAtlasChangesCheckNotice }

constructor TAtlasChangesCheckNotice.Create(const AServices: TAtlasChangesCheckNoticeServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TAtlasChangesCheckNotice.Destroy;
begin
  // Regel 3: Der Hinweis hält einen Rückruf in dieses Objekt und geht mit ihm.
  FreeAndNil(FToast);
  inherited Destroy;
end;

procedure TAtlasChangesCheckNotice.Notify(const AText: string; AHasErrors: Boolean);
var
  mSeverity: TAtlasNotificationSeverity;
begin
  mSeverity := TAtlasNotificationSeverity.Warning;
  if AHasErrors then
  begin
    mSeverity := TAtlasNotificationSeverity.Error;
  end;
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cChangesCheck, mSeverity,
    TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoticeTitle), AText) = TAtlasNotificationMode.Show then
  begin
    FWaiting := AText;
    ShowWaiting;
  end;
end;

procedure TAtlasChangesCheckNotice.ShowWaiting;
var
  mArea: TRect;
begin
  if (FWaiting = '') or not FServices.Active() then
  begin
    Exit;
  end;
  if FToast = nil then
  begin
    FToast := TAtlasNoticeWindow.Create(nil);
    // „Anzeigen“ ist die einzige Antwort.
    FToast.OnAction :=
      procedure(AIndex: Integer)
      begin
        FServices.Show();
      end;
  end;
  mArea := TAtlasPopupArea.Area;
  FToast.Colors := FServices.Colors();
  FToast.SetScaling(TAtlasPopupWindow.MonitorPPI(mArea.BottomRight), 1, '', cFontSize);
  FToast.ShowNotice(TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoticeTitle), FWaiting,
    TArray<string>.Create(TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoticeShow)), mArea);
  FWaiting := '';
end;

procedure TAtlasChangesCheckNotice.Dismiss;
begin
  FWaiting := '';
  if FToast <> nil then
  begin
    FToast.Dismiss;
  end;
end;

end.
