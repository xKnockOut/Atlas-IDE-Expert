/// <summary>Hinweis unten rechts, wenn Atlas in den Änderungen vor dem Commit etwas findet (#2585).</summary>
/// <remarks>
/// Nicht modal, mit „Anzeigen“; der Commit-Dialog bleibt bedienbar. Den Eintrag bekommt die Benachrichtigungszentrale
/// (nur Text, Quelle changesCheck); eingeblendet wird der Hinweis nur im Verhalten „einblenden“, und erst, wenn die IDE
/// vorn liegt. Die Antwort liegt allein im Hinweis, der diesem Objekt gehört: Nach dem Abmelden des Moduls erreicht ihn
/// nichts mehr (Modulregel 3 in docs/Architektur.md).</remarks>
unit Atlas.IDE.VersionControl.ChangesCheck.Hosting.Notice;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Style.Palette,
  Atlas.Vcl.Notifications.Notice,
  Atlas.Vcl.Notifications.Waiting;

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
    FNotice: TAtlasWaitingNotice;
    /// <summary>Fenster des Hinweises; nil, solange keiner eingeblendet wurde.</summary>
    function GetToast: TAtlasNoticeWindow;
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
    property Toast: TAtlasNoticeWindow read GetToast;
  end;

implementation

uses
  Atlas.Plugin.Notifications.Center,
  Atlas.Plugin.Notifications.Contract,
  Atlas.Plugin.Notifications.Sources,
  Atlas.IDE.VersionControl.ChangesCheck.Hosting.Texts;

{ TAtlasChangesCheckNotice }

constructor TAtlasChangesCheckNotice.Create(const AServices: TAtlasChangesCheckNoticeServices);
var
  mShow: TProc;
begin
  inherited Create;
  mShow := AServices.Show;
  FNotice := TAtlasWaitingNotice.Create(AServices.Colors, AServices.Active,
    procedure(AIndex: Integer)
    begin
      // „Anzeigen“ ist die einzige Antwort.
      mShow();
    end);
end;

destructor TAtlasChangesCheckNotice.Destroy;
begin
  FreeAndNil(FNotice);
  inherited Destroy;
end;

procedure TAtlasChangesCheckNotice.Notify(const AText: string; AHasErrors: Boolean);
var
  mSeverity: TAtlasNotificationSeverity;
  mTitle: string;
begin
  mSeverity := TAtlasNotificationSeverity.Warning;
  if AHasErrors then
  begin
    mSeverity := TAtlasNotificationSeverity.Error;
  end;
  mTitle := TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoticeTitle);
  if TAtlasNotificationCenter.Default.Notify(TAtlasNotificationSources.cChangesCheck, mSeverity, mTitle,
    AText) = TAtlasNotificationMode.Show then
  begin
    FNotice.Show(mTitle, AText,
      TArray<string>.Create(TAtlasChangesCheckTexts.Text(TAtlasChangesCheckTextId.NoticeShow)));
  end;
end;

procedure TAtlasChangesCheckNotice.ShowWaiting;
begin
  FNotice.ShowWaiting;
end;

procedure TAtlasChangesCheckNotice.Dismiss;
begin
  FNotice.Dismiss;
end;

function TAtlasChangesCheckNotice.GetToast: TAtlasNoticeWindow;
begin
  Result := FNotice.Toast;
end;

end.
