/// <summary>Hinweis unten rechts nach einem Branch-Wechsel: gespeicherte Sitzung wiederherstellen?</summary>
/// <remarks>
/// Angebot der Arbeitssitzung je Branch (#513): nicht modal, mit „Wiederherstellen“, „Nicht jetzt“ und „Immer
/// automatisch“. Den Eintrag bekommt die Benachrichtigungszentrale (nur Text, Quelle branchSession); eingeblendet wird
/// der Hinweis nur im Verhalten „einblenden“, und erst, wenn die IDE vorn liegt: Wer den Branch in einem anderen
/// Programm wechselt, sähe ihn sonst nicht. Die Antworten liegen allein im Hinweis, der diesem Objekt gehört: Nach
/// dem Abmelden des Moduls erreicht ihn nichts mehr (ADR 0017, Regel 3).</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.Notice;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Notifications.Notice,
  Atlas.IDE.VersionControl.Sessions.Contract;

type
  /// <summary>Was der Hinweis von außen braucht.</summary>
  TAtlasBranchSessionNoticeServices = record
    /// <summary>Jetzige Farben der IDE.</summary>
    Colors: TFunc<TAtlasColors>;
    /// <summary>Liegt die IDE vorn?</summary>
    Active: TFunc<Boolean>;
    /// <summary>Antwort „Wiederherstellen“.</summary>
    Restore: TProc;
    /// <summary>Antwort „Immer automatisch“: gleich wiederherstellen und künftig nicht mehr fragen.</summary>
    Always: TProc;
  end;

  /// <summary>Hinweis zum Angebot einer gespeicherten Sitzung. Nur im Hauptthread.</summary>
  TAtlasBranchSessionNotice = class
  private
    FServices: TAtlasBranchSessionNoticeServices;
    FToast: TAtlasNoticeWindow;
    FBranch: string;
    /// <summary>Text des Angebots, das noch nicht zu sehen war; '' ohne.</summary>
    FWaiting: string;
    /// <summary>Blendet das Angebot AText ein.</summary>
    procedure Display(const AText: string);
    /// <summary>Klick auf die Antwort AIndex; „Nicht jetzt“ schließt nur.</summary>
    procedure Answered(AIndex: Integer);
  public
    /// <summary>Hinweis mit den Zugängen AServices; noch nicht zu sehen.</summary>
    constructor Create(const AServices: TAtlasBranchSessionNoticeServices);
    /// <inheritdoc/>
    destructor Destroy; override;
    /// <summary>Bietet die Sitzung aus ANews an.</summary>
    procedure Offer(const ANews: TAtlasBranchSessionNews);
    /// <summary>Jetziger Branch ist ABranch: Ein Angebot zu einem anderen verschwindet.</summary>
    procedure BranchIs(const ABranch: string);
    /// <summary>Blendet ein wartendes Angebot ein, wenn die IDE jetzt vorn liegt.</summary>
    procedure ShowWaiting;
    /// <summary>Nimmt das Angebot weg, ohne zu antworten.</summary>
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
  Atlas.IDE.VersionControl.Sessions.Hosting.Texts;

const
  /// <summary>Nummern der Antworten in der Reihenfolge der Anzeige; dazwischen liegt „Nicht jetzt“.</summary>
  cAnswerRestore = 0;
  cAnswerAlways = 2;
  /// <summary>Schriftgröße des Hinweises in Punkt.</summary>
  cFontSize = 10;

/// <summary>Beschriftungen der Antworten.</summary>
function Captions: TArray<string>;
begin
  Result := TArray<string>.Create(
    TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.ActionRestore),
    TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.ActionLater),
    TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.ActionAlways));
end;

{ TAtlasBranchSessionNotice }

constructor TAtlasBranchSessionNotice.Create(const AServices: TAtlasBranchSessionNoticeServices);
begin
  inherited Create;
  FServices := AServices;
end;

destructor TAtlasBranchSessionNotice.Destroy;
begin
  // Regel 3: Der Hinweis hält einen Rückruf in dieses Objekt und geht mit ihm.
  FreeAndNil(FToast);
  inherited Destroy;
end;

procedure TAtlasBranchSessionNotice.Offer(const ANews: TAtlasBranchSessionNews);
var
  mText: string;
begin
  FBranch := ANews.Branch;
  mText := TAtlasBranchSessionTexts.NewsText(ANews);
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cBranchSession,
    TAtlasNotificationSeverity.Info, TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.Title),
    mText) = TAtlasNotificationMode.Show then
  begin
    FWaiting := mText;
    ShowWaiting;
  end;
end;

procedure TAtlasBranchSessionNotice.ShowWaiting;
begin
  if (FWaiting <> '') and FServices.Active() then
  begin
    Display(FWaiting);
    FWaiting := '';
  end;
end;

procedure TAtlasBranchSessionNotice.Display(const AText: string);
var
  mArea: TRect;
begin
  if FToast = nil then
  begin
    FToast := TAtlasNoticeWindow.Create(nil);
    FToast.OnAction := Answered;
  end;
  mArea := TAtlasPopupArea.Area;
  FToast.Colors := FServices.Colors();
  FToast.SetScaling(TAtlasPopupWindow.MonitorPPI(mArea.BottomRight), 1, '', cFontSize);
  FToast.ShowNotice(TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.Title), AText, Captions, mArea);
end;

procedure TAtlasBranchSessionNotice.Answered(AIndex: Integer);
begin
  case AIndex of
    cAnswerRestore:
      FServices.Restore();
    cAnswerAlways:
      FServices.Always();
  end;
end;

procedure TAtlasBranchSessionNotice.BranchIs(const ABranch: string);
begin
  if ABranch <> FBranch then
  begin
    Dismiss;
  end;
end;

procedure TAtlasBranchSessionNotice.Dismiss;
begin
  FWaiting := '';
  if FToast <> nil then
  begin
    FToast.Dismiss;
  end;
end;

end.
