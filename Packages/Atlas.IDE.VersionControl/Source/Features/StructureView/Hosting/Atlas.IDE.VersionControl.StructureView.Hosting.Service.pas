/// <summary>Fenster „Atlas-Strukturvergleich“ in der IDE: zwei Stände einer Unit vom Server vergleichen lassen und
/// anzeigen.</summary>
/// <remarks>
/// Fenster „Atlas-Strukturvergleich“ (#3954) in der IDE:
/// - Show zeigt das Fenster mit beiden Ständen, die der Betrachter „Atlas (Struktur)“ von der IDE bekommt.
///   Es kommt sofort zurück: andere Units derselben Änderung und der Vergleich (atlas.server.compareUnits) laufen im
///   Hintergrund. Eine Antwort nach einem neueren Vergleich oder nach dem Abmelden fällt weg.
/// - Ohne Server, ohne Antwort, bei einem Syntaxfehler und bei anderen Dateien zeigt das Fenster den Zeilenvergleich
///   und den Grund.
/// - Doppelklick zeigt die Stelle im Editor; geht das nicht (entfernt, keine Datei), steht es in der Statuszeile.
/// - Dienste reicht die Shell als TAtlasStructureServices herein und gibt das Fenster beim Abmelden frei
///   (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.StructureView.Hosting.Service;

interface

uses
  Atlas.Plugin.Diagnostics.MainThread,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.StructureView.Contract,
  Atlas.IDE.VersionControl.StructureView.Hosting.Frame,
  Atlas.IDE.VersionControl.StructureView.Hosting.Texts;

type
  /// <summary>Fenster „Atlas-Strukturvergleich“ in der IDE; gehört der Shell.</summary>
  TAtlasIdeStructureView = class
  private
    FServices: TAtlasStructureServices;
    FDock: TAtlasFrameDock;
    /// <summary>Gilt, solange es das Fenster gibt; was später kommt, prüft es zuerst.</summary>
    FAlive: IAtlasRequestAlive;
    /// <summary>Nummer des letzten Vergleichs; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    /// <summary>Inhalt des Fensters; nil, solange es nicht offen ist.</summary>
    function Frame: TAtlasStructureFrame;
    /// <summary>Verbindet die Ereignisse von AFrame mit dem Dienst.</summary>
    procedure Wire(AFrame: TAtlasStructureFrame);
    /// <summary>Grund AMessage und der Zeilenvergleich der ganzen Datei.</summary>
    procedure Fallback(AMessage: TAtlasStructureTextId);
    /// <summary>Gehört die Antwort zum gezeigten Vergleich?</summary>
    function IsCurrent(ARequest: Integer): Boolean;
    /// <summary>Lässt AVersions samt AUnits vom Server vergleichen.</summary>
    procedure Compare(ARequest: Integer; const AVersions: TAtlasStructureVersions;
      const AUnits: TArray<TAtlasStructureUnit>);
    /// <summary>Antwort des Servers zum Vergleich ARequest: Änderungen zeigen oder auf Zeilen ausweichen.</summary>
    procedure AnswerArrived(ARequest: Integer; const AAnswer: string);
    /// <summary>Knopf „Textvergleich“: dieselben Fassungen als Text vergleichen.</summary>
    procedure TextCompareClick(Sender: TObject);
    /// <summary>Springt zur Stelle der Änderung AChange im Editor.</summary>
    procedure ShowPlace(Sender: TObject; const AChange: TAtlasStructureChange);
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    constructor Create(const AServices: TAtlasStructureServices);
    /// <summary>Gibt das Fenster frei; spätere Antworten erreichen nichts mehr.</summary>
    destructor Destroy; override;
    /// <summary>Zeigt das Fenster und vergleicht AVersions.</summary>
    procedure Show(const AVersions: TAtlasStructureVersions);
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    procedure ApplyTheme;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.IDE.VersionControl.StructureView.Hosting.View;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasStructureView';
  /// <summary>Der Vergleich rechnet nur; die Grenze gilt einer hängenden Verbindung.</summary>
  cCompareTimeoutMs = 60000;

{ TAtlasIdeStructureView }

constructor TAtlasIdeStructureView.Create(const AServices: TAtlasStructureServices);
begin
  inherited Create;
  FAlive := TAtlasRequestAlive.Create;
  FServices := AServices;
  FDock := TAtlasFrameDock.Create(cIdentifier,
    function: string
    begin
      Result := TAtlasStructureTexts.Text(TAtlasStructureTextId.Caption);
    end, TAtlasStructureFrame,
    procedure(AFrame: TCustomFrame)
    begin
      Wire(TAtlasStructureFrame(AFrame));
    end);
end;

destructor TAtlasIdeStructureView.Destroy;
var
  mFrame: TAtlasStructureFrame;
begin
  // Spätere Antworten erreichen das Objekt nicht mehr; den Frame kann die IDE länger halten.
  FAlive.Kill;
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnTextCompare := nil;
    mFrame.OnShowPlace := nil;
  end;
  FDock.Free;
  inherited;
end;

function TAtlasIdeStructureView.Frame: TAtlasStructureFrame;
begin
  Result := TAtlasStructureFrame(FDock.Frame);
end;

procedure TAtlasIdeStructureView.Wire(AFrame: TAtlasStructureFrame);
begin
  AFrame.OnTextCompare := TextCompareClick;
  AFrame.OnShowPlace := ShowPlace;
end;

procedure TAtlasIdeStructureView.ApplyTheme;
begin
  FDock.ApplyTheme;
end;

procedure TAtlasIdeStructureView.Fallback(AMessage: TAtlasStructureTextId);
begin
  Frame.ShowWholeDiff(TAtlasStructureTexts.Text(AMessage));
end;

function TAtlasIdeStructureView.IsCurrent(ARequest: Integer): Boolean;
begin
  Result := (ARequest = FRequest) and (Frame <> nil);
end;

procedure TAtlasIdeStructureView.Show(const AVersions: TAtlasStructureVersions);
var
  mVersions: TAtlasStructureVersions;
  mRequest: Integer;
  mAlive: IAtlasRequestAlive;
begin
  Inc(FRequest);
  if FDock.Show = nil then
  begin
    Exit;
  end;
  Frame.SetVersions(AVersions);
  if not TAtlasStructureCompareView.CanCompare(AVersions) then
  begin
    Fallback(TAtlasStructureTextId.NotPascal);
    Exit;
  end;
  mVersions := AVersions;
  mRequest := FRequest;
  mAlive := FAlive;
  if not FServices.LoadUnits(mVersions,
    procedure(const AUnits: TArray<TAtlasStructureUnit>)
    begin
      if mAlive.Alive then
      begin
        Compare(mRequest, mVersions, AUnits);
      end;
    end) then
  begin
    // Ohne Versionsverwaltung gibt es keine anderen Units: Verschobenes zählt als entfernt.
    Compare(mRequest, mVersions, nil);
  end;
end;

procedure TAtlasIdeStructureView.Compare(ARequest: Integer; const AVersions: TAtlasStructureVersions;
  const AUnits: TArray<TAtlasStructureUnit>);
var
  mAlive: IAtlasRequestAlive;
begin
  if not IsCurrent(ARequest) then
  begin
    Exit;
  end;
  mAlive := FAlive;
  if not FServices.Run(FServices.Comparison.Command, FServices.Comparison.Arguments(AVersions, AUnits),
    cCompareTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mAlive.Alive then
      begin
        AnswerArrived(ARequest, AAnswer);
      end;
    end) then
  begin
    Fallback(TAtlasStructureTextId.NoServer);
  end;
end;

procedure TAtlasIdeStructureView.AnswerArrived(ARequest: Integer; const AAnswer: string);
var
  mAnswer: TAtlasStructureAnswer;
begin
  if not IsCurrent(ARequest) then
  begin
    Exit;
  end;
  if not FServices.Comparison.Parse(AAnswer, mAnswer) then
  begin
    Fallback(TAtlasStructureTextId.NoAnswer);
  end
  else if not mAnswer.Parsed then
  begin
    Fallback(TAtlasStructureTextId.NotParsed);
  end
  else
  begin
    Frame.SetAnswer(mAnswer);
  end;
end;

procedure TAtlasIdeStructureView.TextCompareClick(Sender: TObject);
begin
  FServices.CompareText(Frame.Heading.Caption, Frame.Versions.Old.Text, Frame.Versions.New.Text);
end;

procedure TAtlasIdeStructureView.ShowPlace(Sender: TObject; const AChange: TAtlasStructureChange);
var
  mPlace: TAtlasStructurePlace;
begin
  if not TAtlasStructureCompareView.TryPlace(Frame.Versions, AChange, mPlace) then
  begin
    Frame.ShowNotice(TAtlasStructureTexts.Fmt(TAtlasStructureTextId.NotInNew, [AChange.Name]));
  end
  else if FServices.ShowPlace(mPlace.FileName, mPlace.Line) then
  begin
    Frame.ShowNotice('');
  end
  else
  begin
    Frame.ShowNotice(TAtlasStructureTexts.Text(TAtlasStructureTextId.NotShown));
  end;
end;

end.
