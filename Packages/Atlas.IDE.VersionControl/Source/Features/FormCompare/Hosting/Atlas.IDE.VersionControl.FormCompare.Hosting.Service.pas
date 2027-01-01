/// <summary>Fenster „Atlas-Formularvergleich“ in der IDE: beide Fassungen holen, vom Server vergleichen lassen und
/// anzeigen.</summary>
/// <remarks>
/// Fenster „Atlas-Formularvergleich“ (#2583) in der IDE:
/// - Show zeigt das Fenster für das Formular im Editor bzw. im Designer und vergleicht es mit der gewählten
///   Basis. Ohne aktuelles Formular bleibt das zuletzt verglichene.
/// - Die Fassung der Basis kommt im Hintergrund aus der Versionsverwaltung, der aktuelle Stand aus Designer, Editor
///   oder von der Platte; den Vergleich macht der Server (atlas.server.compareForms). Eine Antwort nach einer neueren
///   Anfrage oder nach dem Abmelden fällt weg.
/// - Doppelklick wählt die Komponente im Designer; geht das nicht (entfernt, Designer-Modul aus), steht es in der
///   Statuszeile. „Textvergleich …“ zeigt dieselben Fassungen als Text.
/// - Dienste reicht die Shell als TAtlasFormCompareServices herein und gibt das Fenster beim Abmelden frei
///   (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.FormCompare.Hosting.Service;

interface

uses
  System.SysUtils,
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.FormCompare.Contract,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Frame,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Texts;

type
  /// <summary>Fenster „Atlas-Formularvergleich“ in der IDE; gehört der Shell.</summary>
  TAtlasIdeFormCompare = class
  private
    FServices: TAtlasFormCompareServices;
    FDock: TAtlasFrameDock;
    /// <summary>Gilt, solange es das Fenster gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Verglichenes Formular; '' vor dem ersten.</summary>
    FFormFile: string;
    /// <summary>Beide Fassungen des letzten Vergleichs, für den Textvergleich.</summary>
    FOld: TBytes;
    FNew: TBytes;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Inhalt des Fensters; nil, solange es nicht offen ist.</summary>
    function Frame: TAtlasFormCompareFrame;
    /// <summary>Verbindet die Ereignisse von AFrame mit dem Dienst.</summary>
    procedure Wire(AFrame: TAtlasFormCompareFrame);
    /// <summary>Zustand AState mit dem Grund AMessage.</summary>
    procedure Say(AState: TAtlasFormCompareState; AMessage: TAtlasFormCompareTextId);
    /// <summary>Die Basisfassung zur Anfrage ARequest ist da: mit dem Editorinhalt vergleichen lassen.</summary>
    procedure VersionArrived(ARequest: Integer; const AVersion: TAtlasFormVersion);
    /// <summary>Antwort des Servers zur Anfrage ARequest: Änderungen zeigen.</summary>
    procedure AnswerArrived(ARequest: Integer; const AAnswer: string);
    /// <summary>Knopf „Aktualisieren“ oder andere Basis: neu vergleichen.</summary>
    procedure RefreshClick(Sender: TObject);
    /// <summary>Knopf „Textvergleich“: beide Fassungen als Text vergleichen.</summary>
    procedure TextCompareClick(Sender: TObject);
    /// <summary>Holt die Branches zum verglichenen Formular für die Auswahl.</summary>
    procedure LoadBranches;
    /// <summary>Zeigt die Komponente der Änderung AChange im Formular.</summary>
    procedure ShowComponent(Sender: TObject; const AChange: TAtlasFormChange);
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    constructor Create(const AServices: TAtlasFormCompareServices);
    /// <summary>Gibt das Fenster frei; spätere Antworten erreichen nichts mehr.</summary>
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster und vergleicht das aktuelle Formular.</summary>
    procedure Show;
    /// <summary>Aktuelles Formular mit der gewählten Basis vergleichen.</summary>
    procedure Refresh;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Hosting.View;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasFormCompare';
  /// <summary>Grenze für eine hängende Verbindung. Einen zu langen Vergleich bricht vorher der Server ab, nach
  /// requestTimeoutMs (Vorgabe 10 Sekunden).</summary>
  cCompareTimeoutMs = 60000;

function UiText(AId: TAtlasFormCompareTextId): string;
begin
  Result := TAtlasFormCompareTexts.Text(AId);
end;

{ TAtlasIdeFormCompare }

constructor TAtlasIdeFormCompare.Create(const AServices: TAtlasFormCompareServices);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FServices := AServices;
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := UiText(TAtlasFormCompareTextId.Caption);
    end, TAtlasFormCompareFrame,
    procedure(AFrame: TCustomFrame)
    begin
      Wire(TAtlasFormCompareFrame(AFrame));
    end);
end;

destructor TAtlasIdeFormCompare.Destroy;
var
  mFrame: TAtlasFormCompareFrame;
begin
  // Spätere Antworten erreichen das Objekt nicht mehr; den Frame kann die IDE länger halten.
  FAlive.Kill;
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnRefresh := nil;
    mFrame.OnTextCompare := nil;
    mFrame.OnShowComponent := nil;
  end;
  FDock.Free;
  inherited;
end;

function TAtlasIdeFormCompare.Frame: TAtlasFormCompareFrame;
begin
  Result := TAtlasFormCompareFrame(FDock.Frame);
end;

procedure TAtlasIdeFormCompare.Wire(AFrame: TAtlasFormCompareFrame);
begin
  AFrame.OnRefresh := RefreshClick;
  AFrame.OnTextCompare := TextCompareClick;
  AFrame.OnShowComponent := ShowComponent;
end;

procedure TAtlasIdeFormCompare.Show;
begin
  if FDock.Show <> nil then
  begin
    Refresh;
  end;
end;

procedure TAtlasIdeFormCompare.ApplyTheme;
begin
  FDock.ApplyTheme;
end;

procedure TAtlasIdeFormCompare.Say(AState: TAtlasFormCompareState; AMessage: TAtlasFormCompareTextId);
begin
  if Frame <> nil then
  begin
    Frame.ShowState(AState, FFormFile, UiText(AMessage));
  end;
end;

procedure TAtlasIdeFormCompare.Refresh;
var
  mCurrent: string;
  mBase: TAtlasVcsBase;
  mRequest: Integer;
  mAlive: IAtlasRequestAlive;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  mAlive := FAlive;
  mCurrent := FServices.CurrentForm();
  if mCurrent <> '' then
  begin
    if not TPathKeys.Same(mCurrent, FFormFile) then
    begin
      // Eine andere Datei kann in einer anderen Arbeitskopie liegen.
      Frame.SetBranches(nil);
    end;
    FFormFile := mCurrent;
  end;
  if (FFormFile <> '') and Frame.NeedsBranches then
  begin
    LoadBranches;
  end;
  if FFormFile = '' then
  begin
    Say(TAtlasFormCompareState.Empty, TAtlasFormCompareTextId.NoForm);
  end
  else if not Frame.SelectedBase(mBase) then
  begin
    Say(TAtlasFormCompareState.Empty, TAtlasFormCompareTextId.NameMissing);
  end
  else
  begin
    Say(TAtlasFormCompareState.Loading, TAtlasFormCompareTextId.Loading);
    if not FServices.LoadVersion(FFormFile, mBase,
      procedure(const AVersion: TAtlasFormVersion)
      begin
        if mAlive.Alive then
        begin
          VersionArrived(mRequest, AVersion);
        end;
      end) then
    begin
      Say(TAtlasFormCompareState.Failed, TAtlasFormCompareTextId.NoVcs);
    end;
  end;
end;

procedure TAtlasIdeFormCompare.VersionArrived(ARequest: Integer; const AVersion: TAtlasFormVersion);
var
  mAlive: IAtlasRequestAlive;
  mBase: TAtlasVcsBase;
begin
  if (ARequest <> FRequest) or (Frame = nil) then
  begin
    Exit;
  end;
  if AVersion.Outcome <> TAtlasVcsOutcome.Ok then
  begin
    Frame.SelectedBase(mBase);
    Frame.ShowState(TAtlasFormCompareState.Failed, FFormFile, TAtlasFormCompareView.Failure(AVersion, mBase));
    Exit;
  end;
  FOld := AVersion.Content;
  FNew := FServices.CurrentContent(FFormFile);
  mAlive := FAlive;
  if not FServices.Run(FServices.Comparison.Command, FServices.Comparison.Arguments(FOld, FNew), cCompareTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mAlive.Alive then
      begin
        AnswerArrived(ARequest, AAnswer);
      end;
    end) then
  begin
    Say(TAtlasFormCompareState.Failed, TAtlasFormCompareTextId.NoServer);
  end;
end;

procedure TAtlasIdeFormCompare.AnswerArrived(ARequest: Integer; const AAnswer: string);
var
  mChanges: TAtlasFormChanges;
begin
  if (ARequest <> FRequest) or (Frame = nil) then
  begin
    Exit;
  end;
  if FServices.Comparison.IsUnreadable(AAnswer) then
  begin
    Say(TAtlasFormCompareState.Unreadable, TAtlasFormCompareTextId.Unreadable);
  end
  else if FServices.Comparison.Parse(AAnswer, mChanges) then
  begin
    Frame.SetChanges(mChanges);
  end
  else
  begin
    Say(TAtlasFormCompareState.Failed, TAtlasFormCompareTextId.NoAnswer);
  end;
end;

procedure TAtlasIdeFormCompare.RefreshClick(Sender: TObject);
begin
  Refresh;
end;

procedure TAtlasIdeFormCompare.TextCompareClick(Sender: TObject);
begin
  FServices.CompareText(Frame.Heading.Caption, TAtlasFormCompareView.VersionText(FServices.Comparison, FOld),
    TAtlasFormCompareView.VersionText(FServices.Comparison, FNew));
end;

procedure TAtlasIdeFormCompare.LoadBranches;
var
  mFormFile: string;
  mAlive: IAtlasRequestAlive;
begin
  mFormFile := FFormFile;
  mAlive := FAlive;
  FServices.LoadBranches(mFormFile,
    procedure(ABranches: TArray<string>)
    begin
      // Inzwischen ein anderes Formular: Dessen Branches hat Refresh selbst angefragt.
      if mAlive.Alive and (Frame <> nil) and TPathKeys.Same(mFormFile, FFormFile) then
      begin
        Frame.SetBranches(ABranches);
      end;
    end);
end;

procedure TAtlasIdeFormCompare.ShowComponent(Sender: TObject; const AChange: TAtlasFormChange);
var
  mComponent: string;
begin
  if not FServices.Comparison.DesignerPath(AChange, mComponent) or
    not FServices.SelectComponent(FFormFile, mComponent, AChange.PropertyName) then
  begin
    Frame.ShowNotice(TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.NotSelected, [AChange.Component]));
  end;
end;

end.
