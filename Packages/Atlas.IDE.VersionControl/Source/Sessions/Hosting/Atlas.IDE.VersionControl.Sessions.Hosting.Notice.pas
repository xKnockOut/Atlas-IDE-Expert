/// <summary>Hinweis unten rechts nach einem Branch-Wechsel: gespeicherte Sitzung wiederherstellen?</summary>
/// <remarks>
/// Angebot der Arbeitssitzung je Branch (#513): nicht modal, mit „Wiederherstellen“, „Nicht jetzt“ und „Immer
/// automatisch“. Den Eintrag bekommt die Benachrichtigungszentrale (nur Text, Quelle branchSession); eingeblendet wird
/// der Hinweis nur im Verhalten „einblenden“, und erst, wenn die IDE vorn liegt: Wer den Branch in einem anderen
/// Programm wechselt, sähe ihn sonst nicht. Die Antworten liegen allein im Hinweis, der diesem Objekt gehört: Nach
/// dem Abmelden des Moduls erreicht ihn nichts mehr (Modulregel 3 in docs/Architektur.md).</remarks>
unit Atlas.IDE.VersionControl.Sessions.Hosting.Notice;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Notifications.Notice,
  Atlas.Vcl.Notifications.Waiting,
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
    FNotice: TAtlasWaitingNotice;
    FBranch: string;
    /// <summary>Fenster des Hinweises; nil, solange keiner eingeblendet wurde.</summary>
    function GetToast: TAtlasNoticeWindow;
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
    property Toast: TAtlasNoticeWindow read GetToast;
  end;

implementation

uses
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.VersionControl.Sessions.Hosting.Texts;

const
  /// <summary>Nummern der Antworten in der Reihenfolge der Anzeige; dazwischen liegt „Nicht jetzt“.</summary>
  cAnswerRestore = 0;
  cAnswerAlways = 2;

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
  FNotice := TAtlasWaitingNotice.Create(AServices.Colors, AServices.Active,
    procedure(AIndex: Integer)
    begin
      Answered(AIndex);
    end);
end;

destructor TAtlasBranchSessionNotice.Destroy;
begin
  // Regel 3: Der Hinweis hält einen Rückruf in dieses Objekt und geht mit ihm.
  FreeAndNil(FNotice);
  inherited Destroy;
end;

procedure TAtlasBranchSessionNotice.Offer(const ANews: TAtlasBranchSessionNews);
var
  mTitle, mText: string;
begin
  FBranch := ANews.Branch;
  mTitle := TAtlasBranchSessionTexts.Text(TAtlasBranchSessionTextId.Title);
  mText := TAtlasBranchSessionTexts.NewsText(ANews);
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cBranchSession,
    TAtlasNotificationSeverity.Info, mTitle, mText) = TAtlasNotificationMode.Show then
  begin
    FNotice.Show(mTitle, mText, Captions);
  end;
end;

procedure TAtlasBranchSessionNotice.ShowWaiting;
begin
  FNotice.ShowWaiting;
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
  FNotice.Dismiss;
end;

function TAtlasBranchSessionNotice.GetToast: TAtlasNoticeWindow;
begin
  Result := FNotice.Toast;
end;

end.
