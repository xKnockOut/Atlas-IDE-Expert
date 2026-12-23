/// <summary>Fenster „Atlas-Strukturvergleich“ in der IDE: zwei Stände einer Unit vom Server vergleichen lassen und
/// anzeigen.</summary>
/// <remarks>
/// Fenster „Atlas-Strukturvergleich“ (#3954) in der IDE:
/// - ShowDifference zeigt das Fenster mit beiden Ständen, die der Betrachter „Atlas (Struktur)“ von der IDE bekommt.
///   Es kommt sofort zurück: andere Units derselben Änderung und der Vergleich (atlas.server.compareUnits) laufen im
///   Hintergrund. Eine Antwort nach einem neueren Vergleich oder nach dem Abmelden fällt weg.
/// - Ohne Server, ohne Antwort, bei einem Syntaxfehler, bei anderen Dateien und wenn sich nur außerhalb von Klassen und
///   Methoden etwas geändert hat, zeigt das Fenster den Zeilenvergleich und den Grund.
/// - Doppelklick zeigt die Stelle im Editor; geht das nicht (entfernt, keine Datei), steht es in der Statuszeile.
/// - Dienste reicht die Shell als TAtlasStructureServices herein und nimmt sie beim Abmelden zurück (Regel 3).
/// Nur im Hauptthread.</remarks>
unit Atlas.IDE.VersionControl.StructureView.Hosting.Service;

interface

uses
  Atlas.IDE.VersionControl.StructureView.Contract;

type
  /// <summary>Fenster „Atlas-Strukturvergleich“ in der IDE: anmelden, zeigen, abmelden.</summary>
  TAtlasIdeStructureView = class
  private class var
    FState: TObject;
  public
    /// <summary>Meldet das Fenster mit den Diensten AServices an.</summary>
    class procedure Install(const AServices: TAtlasStructureServices); static;
    /// <summary>Gibt Zustand und Fenster frei; spätere Antworten erreichen nichts mehr.</summary>
    class procedure Uninstall; static;
    /// <summary>Ist das Fenster angemeldet?</summary>
    class function Installed: Boolean; static;
    /// <summary>Zeigt das Fenster und vergleicht AVersions; wirkungslos ohne Anmeldung.</summary>
    class procedure ShowDifference(const AVersions: TAtlasStructureVersions); static;
    /// <summary>Wendet das IDE-Thema auf das Fenster an.</summary>
    class procedure ThemeChanged; static;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Forms,
  Atlas.ToolsApi.Windows.FrameDock,
  Atlas.IDE.VersionControl.StructureView.Hosting.View,
  Atlas.IDE.VersionControl.StructureView.Hosting.Frame,
  Atlas.IDE.VersionControl.StructureView.Hosting.Texts;

const
  /// <summary>Kennung des Fensters im Desktop der IDE.</summary>
  cIdentifier = 'AtlasStructureView';
  /// <summary>Der Vergleich rechnet nur; die Grenze gilt einer hängenden Verbindung.</summary>
  cCompareTimeoutMs = 60000;

type
  TStructureWindow = class
  private
    FServices: TAtlasStructureServices;
    FDock: TAtlasFrameDock;
    /// <summary>Nummer des letzten Vergleichs; ältere Antworten fallen weg.</summary>
    FRequest: Integer;
    function Frame: TAtlasStructureFrame;
    procedure Wire(AFrame: TAtlasStructureFrame);
    /// <summary>Grund AMessage und der Zeilenvergleich der ganzen Datei.</summary>
    procedure Fallback(AMessage: TAtlasStructureTextId);
    /// <summary>Gehört die Antwort zum gezeigten Vergleich?</summary>
    function IsCurrent(ARequest: Integer): Boolean;
    /// <summary>Lässt AVersions samt AUnits vom Server vergleichen.</summary>
    procedure Compare(ARequest: Integer; const AVersions: TAtlasStructureVersions;
      const AUnits: TArray<TAtlasStructureUnit>);
    procedure AnswerArrived(ARequest: Integer; const AAnswer: string);
    procedure TextCompareClick(Sender: TObject);
    procedure ShowPlace(Sender: TObject; const AChange: TAtlasStructureChange);
  public
    constructor Create(const AServices: TAtlasStructureServices);
    destructor Destroy; override;
    procedure Show(const AVersions: TAtlasStructureVersions);
    procedure ApplyTheme;
  end;

var
  /// <summary>Wechselt, sobald ein Fenster entsteht oder geht: Eine Antwort prüft sie, bevor sie das Objekt anfasst.
  /// </summary>
  GGeneration: Integer;

{ TStructureWindow }

constructor TStructureWindow.Create(const AServices: TAtlasStructureServices);
begin
  inherited Create;
  Inc(GGeneration);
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

destructor TStructureWindow.Destroy;
var
  mFrame: TAtlasStructureFrame;
begin
  // Spätere Antworten erreichen das Objekt nicht mehr; den Frame kann die IDE länger halten.
  Inc(GGeneration);
  mFrame := Frame;
  if mFrame <> nil then
  begin
    mFrame.OnTextCompare := nil;
    mFrame.OnShowPlace := nil;
  end;
  FDock.Free;
  inherited;
end;

function TStructureWindow.Frame: TAtlasStructureFrame;
begin
  Result := TAtlasStructureFrame(FDock.Frame);
end;

procedure TStructureWindow.Wire(AFrame: TAtlasStructureFrame);
begin
  AFrame.OnTextCompare := TextCompareClick;
  AFrame.OnShowPlace := ShowPlace;
end;

procedure TStructureWindow.ApplyTheme;
begin
  FDock.ApplyTheme;
end;

procedure TStructureWindow.Fallback(AMessage: TAtlasStructureTextId);
begin
  Frame.ShowWholeDiff(TAtlasStructureTexts.Text(AMessage));
end;

function TStructureWindow.IsCurrent(ARequest: Integer): Boolean;
begin
  Result := (ARequest = FRequest) and (Frame <> nil);
end;

procedure TStructureWindow.Show(const AVersions: TAtlasStructureVersions);
var
  mVersions: TAtlasStructureVersions;
  mRequest: Integer;
  mGeneration: Integer;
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
  mGeneration := GGeneration;
  if not FServices.LoadUnits(mVersions,
    procedure(const AUnits: TArray<TAtlasStructureUnit>)
    begin
      if mGeneration = GGeneration then
      begin
        Compare(mRequest, mVersions, AUnits);
      end;
    end) then
  begin
    // Ohne Versionsverwaltung gibt es keine anderen Units: Verschobenes zählt als entfernt.
    Compare(mRequest, mVersions, nil);
  end;
end;

procedure TStructureWindow.Compare(ARequest: Integer; const AVersions: TAtlasStructureVersions;
  const AUnits: TArray<TAtlasStructureUnit>);
var
  mGeneration: Integer;
begin
  if not IsCurrent(ARequest) then
  begin
    Exit;
  end;
  mGeneration := GGeneration;
  if not FServices.Run(TAtlasStructureCompareView.cCommand, TAtlasStructureCompareView.Arguments(AVersions, AUnits),
    cCompareTimeoutMs,
    procedure(AAnswer: string)
    begin
      if mGeneration = GGeneration then
      begin
        AnswerArrived(ARequest, AAnswer);
      end;
    end) then
  begin
    Fallback(TAtlasStructureTextId.NoServer);
  end;
end;

procedure TStructureWindow.AnswerArrived(ARequest: Integer; const AAnswer: string);
var
  mAnswer: TAtlasStructureAnswer;
  mReason: TAtlasStructureTextId;
begin
  if not IsCurrent(ARequest) then
  begin
    Exit;
  end;
  if not TAtlasStructureCompareView.Parse(AAnswer, mAnswer) then
  begin
    Fallback(TAtlasStructureTextId.NoAnswer);
  end
  else if TAtlasStructureCompareView.NeedsWholeDiff(mAnswer, mReason) then
  begin
    Fallback(mReason);
  end
  else
  begin
    Frame.SetAnswer(mAnswer);
  end;
end;

procedure TStructureWindow.TextCompareClick(Sender: TObject);
begin
  FServices.CompareText(Frame.Heading.Caption, Frame.Versions.Old.Text, Frame.Versions.New.Text);
end;

procedure TStructureWindow.ShowPlace(Sender: TObject; const AChange: TAtlasStructureChange);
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

{ TAtlasIdeStructureView }

class procedure TAtlasIdeStructureView.Install(const AServices: TAtlasStructureServices);
begin
  FreeAndNil(FState);
  FState := TStructureWindow.Create(AServices);
end;

class procedure TAtlasIdeStructureView.Uninstall;
begin
  FreeAndNil(FState);
end;

class function TAtlasIdeStructureView.Installed: Boolean;
begin
  Result := FState <> nil;
end;

class procedure TAtlasIdeStructureView.ShowDifference(const AVersions: TAtlasStructureVersions);
begin
  if FState <> nil then
  begin
    TStructureWindow(FState).Show(AVersions);
  end;
end;

class procedure TAtlasIdeStructureView.ThemeChanged;
begin
  if FState <> nil then
  begin
    TStructureWindow(FState).ApplyTheme;
  end;
end;

end.
