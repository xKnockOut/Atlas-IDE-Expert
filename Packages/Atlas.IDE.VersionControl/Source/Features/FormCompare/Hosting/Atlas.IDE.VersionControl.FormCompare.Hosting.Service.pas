/// <summary>Fenster „Atlas-Formularvergleich“ in der IDE: beide Fassungen holen, vom Server vergleichen lassen und
/// anzeigen.</summary>
/// <remarks>
/// Fenster „Atlas-Formularvergleich“ (#2583) in der IDE:
/// - ShowWindow zeigt das Fenster für das Formular im Editor bzw. im Designer und vergleicht es mit der gewählten
///   Basis. Ohne aktuelles Formular bleibt das zuletzt verglichene.
/// - Die Fassung der Basis kommt im Hintergrund aus der Versionsverwaltung, der aktuelle Stand aus Designer, Editor
///   oder von der Platte; den Vergleich macht der Server (atlas.server.compareForms). Eine Antwort nach einer neueren
///   Anfrage oder nach dem Abmelden fällt weg.
/// - Doppelklick wählt die Komponente im Designer; geht das nicht (entfernt, Designer-Modul aus), steht es in der
///   Statuszeile. „Textvergleich …“ zeigt dieselben Fassungen als Text.
/// - Dienste reicht die Shell als TAtlasFormCompareServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.FormCompare.Hosting.Service;

interface

uses
  Atlas.IDE.VersionControl.FormCompare.Contract;

type
  /// <summary>Fenster „Atlas-Formularvergleich“ in der IDE: anmelden, zeigen, abmelden.</summary>
  TAtlasIdeFormCompare = class
  private class var
    FState: TObject;
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    class procedure Install(const AServices: TAtlasFormCompareServices); static;
    /// <summary>Gibt Zustand und Fenster frei; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Uninstall; static;
    /// <summary>Ist das Fenster angemeldet?</summary>
    class function Installed: Boolean; static;
    /// <summary>Zeigt das Fenster und vergleicht das aktuelle Formular.</summary>
    class procedure ShowWindow; static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.Text.PathKeys,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.VersionControl.Repository.Contract,
  Atlas.VersionControl.Repository.Contract.Comparison,
  Atlas.IDE.VersionControl.FormCompare.Hosting.View,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Frame,
  Atlas.IDE.VersionControl.FormCompare.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasFormCompare';
  /// <summary>Grenze für eine hängende Verbindung. Einen zu langen Vergleich bricht vorher der Server ab, nach
  /// requestTimeoutMs (Vorgabe 10 Sekunden).</summary>
  cCompareTimeoutMs = 60000;

type
  TFormCompareWindow = class
  private
    FServices: TAtlasFormCompareServices;
    FDock: TAtlasFrameDock;
    /// <summary>Verglichenes Formular; '' vor dem ersten.</summary>
    FFormFile: string;
    /// <summary>Beide Fassungen des letzten Vergleichs, für den Textvergleich.</summary>
    FOld: TBytes;
    FNew: TBytes;
    /// <summary>Nummer der letzten Anfrage; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    function Frame: TAtlasFormCompareFrame;
    procedure Wire(AFrame: TAtlasFormCompareFrame);
    /// <summary>Zustand AState mit dem Grund AMessage.</summary>
    procedure Say(AState: TAtlasFormCompareState; AMessage: TAtlasFormCompareTextId);
    procedure VersionArrived(ARequest: Integer; const AVersion: TAtlasFormVersion);
    procedure AnswerArrived(ARequest: Integer; const AAnswer: string);
    procedure RefreshClick(Sender: TObject);
    procedure TextCompareClick(Sender: TObject);
    /// <summary>Holt die Branches zum verglichenen Formular für die Auswahl.</summary>
    procedure LoadBranches;
    procedure ShowComponent(Sender: TObject; const AChange: TAtlasFormChange);
  public
    constructor Create(const AServices: TAtlasFormCompareServices);
    destructor Destroy; override;
    procedure Show;
    /// <summary>Aktuelles Formular mit der gewählten Basis vergleichen.</summary>
    procedure Refresh;
    procedure ApplyTheme;
  end;

var
  /// <summary>Wechselt, sobald ein Fenster entsteht oder geht: Eine Antwort prüft sie, bevor sie das Objekt anfasst.
  /// </summary>
  GGeneration: Integer;

function UiText(AId: TAtlasFormCompareTextId): string;
begin
  Result := TAtlasFormCompareTexts.Text(AId);
end;

{ TFormCompareWindow }

constructor TFormCompareWindow.Create(const AServices: TAtlasFormCompareServices);
begin
  inherited Create;
  Inc(GGeneration);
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

destructor TFormCompareWindow.Destroy;
var
  mFrame: TAtlasFormCompareFrame;
begin
  // Spätere Antworten erreichen das Objekt nicht mehr; den Frame kann die IDE länger halten.
  Inc(GGeneration);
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

function TFormCompareWindow.Frame: TAtlasFormCompareFrame;
begin
  Result := TAtlasFormCompareFrame(FDock.Frame);
end;

procedure TFormCompareWindow.Wire(AFrame: TAtlasFormCompareFrame);
begin
  AFrame.OnRefresh := RefreshClick;
  AFrame.OnTextCompare := TextCompareClick;
  AFrame.OnShowComponent := ShowComponent;
end;

procedure TFormCompareWindow.Show;
begin
  if FDock.Show <> nil then
  begin
    Refresh;
  end;
end;

procedure TFormCompareWindow.ApplyTheme;
begin
  FDock.ApplyTheme;
end;

procedure TFormCompareWindow.Say(AState: TAtlasFormCompareState; AMessage: TAtlasFormCompareTextId);
begin
  if Frame <> nil then
  begin
    Frame.ShowState(AState, FFormFile, UiText(AMessage));
  end;
end;

procedure TFormCompareWindow.Refresh;
var
  mCurrent: string;
  mBase: TAtlasVcsBase;
  mRequest: Integer;
  mGeneration: Integer;
begin
  if Frame = nil then
  begin
    Exit;
  end;
  Inc(FRequest);
  mRequest := FRequest;
  mGeneration := GGeneration;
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
        if mGeneration = GGeneration then
        begin
          VersionArrived(mRequest, AVersion);
        end;
      end) then
    begin
      Say(TAtlasFormCompareState.Failed, TAtlasFormCompareTextId.NoVcs);
    end;
  end;
end;

procedure TFormCompareWindow.VersionArrived(ARequest: Integer; const AVersion: TAtlasFormVersion);
var
  mGeneration: Integer;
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
  mGeneration := GGeneration;
  if not FServices.Run(FServices.Comparison.Command, FServices.Comparison.Arguments(FOld, FNew), cCompareTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mGeneration = GGeneration then
      begin
        AnswerArrived(ARequest, AAnswer);
      end;
    end) then
  begin
    Say(TAtlasFormCompareState.Failed, TAtlasFormCompareTextId.NoServer);
  end;
end;

procedure TFormCompareWindow.AnswerArrived(ARequest: Integer; const AAnswer: string);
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

procedure TFormCompareWindow.RefreshClick(Sender: TObject);
begin
  Refresh;
end;

procedure TFormCompareWindow.TextCompareClick(Sender: TObject);
begin
  FServices.CompareText(Frame.Heading.Caption, TAtlasFormCompareView.VersionText(FServices.Comparison, FOld),
    TAtlasFormCompareView.VersionText(FServices.Comparison, FNew));
end;

procedure TFormCompareWindow.LoadBranches;
var
  mFormFile: string;
  mGeneration: Integer;
begin
  mFormFile := FFormFile;
  mGeneration := GGeneration;
  FServices.LoadBranches(mFormFile,
    procedure(ABranches: TArray<string>)
    begin
      // Inzwischen ein anderes Formular: Dessen Branches hat Refresh selbst angefragt.
      if (mGeneration = GGeneration) and (Frame <> nil) and TPathKeys.Same(mFormFile, FFormFile) then
      begin
        Frame.SetBranches(ABranches);
      end;
    end);
end;

procedure TFormCompareWindow.ShowComponent(Sender: TObject; const AChange: TAtlasFormChange);
var
  mComponent: string;
begin
  if not FServices.Comparison.DesignerPath(AChange, mComponent) or
    not FServices.SelectComponent(FFormFile, mComponent, AChange.PropertyName) then
  begin
    Frame.ShowNotice(TAtlasFormCompareTexts.Fmt(TAtlasFormCompareTextId.NotSelected, [AChange.Component]));
  end;
end;

{ TAtlasIdeFormCompare }

class procedure TAtlasIdeFormCompare.Install(const AServices: TAtlasFormCompareServices);
begin
  FreeAndNil(FState);
  FState := TFormCompareWindow.Create(AServices);
end;

class procedure TAtlasIdeFormCompare.Uninstall;
begin
  FreeAndNil(FState);
end;

class function TAtlasIdeFormCompare.Installed: Boolean;
begin
  Result := FState <> nil;
end;

class procedure TAtlasIdeFormCompare.ShowWindow;
begin
  if FState <> nil then
  begin
    TFormCompareWindow(FState).Show;
  end;
end;

class procedure TAtlasIdeFormCompare.ThemeChanged;
begin
  if FState <> nil then
  begin
    TFormCompareWindow(FState).ApplyTheme;
  end;
end;

end.
