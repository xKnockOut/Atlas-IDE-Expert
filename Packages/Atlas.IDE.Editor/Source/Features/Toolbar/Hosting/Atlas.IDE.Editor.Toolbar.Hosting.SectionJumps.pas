/// <summary>Abschnittssprünge der Editorleiste mit Rücksprung zum Ausgangspunkt.</summary>
/// <remarks>
/// Arbeitet auch ohne sichtbare Leiste (Palette, Menü, Tasten, #1101). Ein Sprung setzt die Zielzeile ins obere Drittel
/// und merkt die Ausgangszeile (IAtlasReturnPoints, der erste Ausgangspunkt bleibt). Track verschiebt sie mit
/// eingefügten bzw. gelöschten Zeilen; Rückkehr auf die Zeile (Knopf, Alt+← oder von Hand) erledigt sie. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.Toolbar.Hosting.SectionJumps;

interface

uses
  System.SysUtils,
  System.Generics.Collections,
  ToolsAPI,
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Localization.Strings,
  Atlas.IDE.Editor.Toolbar.Contract;

type
  /// <summary>Sprünge zu den Abschnitten der aktiven Datei und zurück.</summary>
  TAtlasIdeSectionJumps = class
  private
    FParts: TAtlasToolbarParts;
    FSay: TProc<string>;
    /// <summary>Zeilenzahl je Datei für das Verschieben der Rücksprungpunkte.</summary>
    FLineCounts: TDictionary<string, Integer>;
    FLastFile: string;
    FLastLine: Integer;
    /// <summary>Text AId mit AArgs in die Meldungsansicht schreiben, wenn der Dienst gesetzt ist.</summary>
    procedure Say(AId: TAtlasTextId; const AArgs: array of const);
    /// <summary>Methode in Zeile ALine von AFileName aus der Gliederung; '' ohne.</summary>
    function ContextOf(const AView: IOTAEditView; const AFileName: string; ALine: Integer): string;
  public
    /// <summary>AParts: Rechnung, Rücksprungpunkte und Abschnitte; ASay: Zeile in der Meldungsansicht.</summary>
    constructor Create(const AParts: TAtlasToolbarParts; const ASay: TProc<string>);
    destructor Destroy; override;
    /// <summary>Zum Abschnitt ATarget der aktiven Datei springen und den Ausgangspunkt merken; ohne Abschnitt eine
    /// Meldung.</summary>
    procedure GoToSection(ATarget: TAtlasSectionTarget);
    /// <summary>Zurück zum Ausgangspunkt des letzten Abschnittssprungs in der aktiven Datei.</summary>
    procedure ReturnFromSection;
    /// <summary>Rücksprungpunkte mit eingefügten bzw. gelöschten Zeilen verschieben (wie der Navigationsverlauf) und
    /// erledigen, wenn der Cursor (Zeile ALine) auf die Zeile zurückkommt.</summary>
    procedure Track(const AView: IOTAEditView; const AFileName: string; ALine: Integer);
    /// <summary>Rücksprungpunkte geschlossener Dateien vergessen.</summary>
    procedure ForgetClosedFiles;
    /// <summary>Abschnitte aus dem aktuellen Text von AView lesen; liefert den Dateinamen.</summary>
    function ReadSections(const AView: IOTAEditView): string;
  end;

implementation

uses
  Atlas.Text.PathKeys,
  Atlas.Plugin.Diagnostics.Guard,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Navigation,
  Atlas.ToolsApi.Editor.Snapshot,
  Atlas.ToolsApi.Outline.Cache,
  Atlas.IDE.Editor.Toolbar.Hosting.FindMethod;

function SectionCaption(ATarget: TAtlasSectionTarget): string;
begin
  case ATarget of
    TAtlasSectionTarget.InterfacePart:
      Result := TAtlasStrings.Text(TAtlasTextId.GotoInterfaceCommand);
    TAtlasSectionTarget.ImplementationPart:
      Result := TAtlasStrings.Text(TAtlasTextId.GotoImplementationCommand);
    TAtlasSectionTarget.UsesClause:
      Result := TAtlasStrings.Text(TAtlasTextId.GotoUsesCommand);
  else
    Result := TAtlasStrings.Text(TAtlasTextId.GotoInitializationCommand);
  end;
end;

{ TAtlasIdeSectionJumps }

constructor TAtlasIdeSectionJumps.Create(const AParts: TAtlasToolbarParts; const ASay: TProc<string>);
begin
  inherited Create;
  FParts := AParts;
  FSay := ASay;
  FLineCounts := TDictionary<string, Integer>.Create;
  FLastLine := -1;
end;

destructor TAtlasIdeSectionJumps.Destroy;
begin
  FLineCounts.Free;
  inherited Destroy;
end;

procedure TAtlasIdeSectionJumps.Say(AId: TAtlasTextId; const AArgs: array of const);
begin
  if Assigned(FSay) then
  begin
    FSay(TAtlasStrings.Fmt(AId, AArgs));
  end;
end;

function TAtlasIdeSectionJumps.ReadSections(const AView: IOTAEditView): string;
var
  mSnapshot: TAtlasEditorSnapshot;
begin
  mSnapshot := TAtlasEditorSnapshots.Get(AView);
  FParts.Sections.Read(mSnapshot.FileName, mSnapshot.Text, mSnapshot.Version);
  Result := mSnapshot.FileName;
  if Result = '' then
  begin
    Result := AView.Buffer.FileName;
  end;
end;

function TAtlasIdeSectionJumps.ContextOf(const AView: IOTAEditView; const AFileName: string; ALine: Integer): string;
var
  mOutline: TAtlasOutlineSnapshot;
begin
  Result := '';
  mOutline := TAtlasIdeOutlineCache.Refresh(AView);
  if (mOutline.Status = TAtlasOutlineStatus.Ready) and TPathKeys.Same(mOutline.FileName, AFileName) then
  begin
    Result := FParts.Points.ContextAt(mOutline.Nodes, ALine);
  end;
end;

procedure TAtlasIdeSectionJumps.GoToSection(ATarget: TAtlasSectionTarget);
var
  mView: IOTAEditView;
  mFileName, mContext: string;
  mLine, mCharacter, mTargetLine, mTargetCharacter: Integer;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if (mView = nil) or not TAtlasIdeFindMethod.CaretOf(mView, mLine, mCharacter) then
  begin
    Exit;
  end;
  mFileName := ReadSections(mView);
  if not FParts.Sections.Target(ATarget, mLine, mCharacter, mTargetLine, mTargetCharacter) then
  begin
    Say(TAtlasTextId.EditorToolbarNoSection, [SectionCaption(ATarget)]);
    Exit;
  end;
  // Methode der Ausgangszeile für den Tooltip „Zurück zu Zeile 214 · TfrmKunde.btnSpeichernClick“.
  mContext := ContextOf(mView, mFileName, mLine);
  TAtlasGuard.Log(Format('Editorleiste: Abschnittssprung %d', [Ord(ATarget)]));
  TAtlasIdeNavigation.GoToLocation(mFileName, mTargetLine, mTargetCharacter);
  // Ziel ins obere Drittel: Darunter steht, was zum Abschnitt gehört.
  mView := TAtlasEditorBuffer.ActiveView;
  if mView <> nil then
  begin
    mView.SetTopLeft(FParts.Plan.TopRow(mTargetLine, mView.ViewSize.cy), mView.LeftColumn);
    mView.Paint;
  end;
  FParts.Points.Jumped(mFileName, mLine, mTargetLine, mContext);
end;

procedure TAtlasIdeSectionJumps.ReturnFromSection;
var
  mView: IOTAEditView;
  mFileName: string;
  mPoint: TAtlasReturnPoint;
begin
  mView := TAtlasEditorBuffer.ActiveView;
  if mView = nil then
  begin
    Exit;
  end;
  mFileName := mView.Buffer.FileName;
  if not FParts.Points.Find(mFileName, mPoint) then
  begin
    Say(TAtlasTextId.EditorToolbarNoReturn, []);
    Exit;
  end;
  // Auf das erste Zeichen der Zeile; die Spalte merkt sich der Sprung nicht.
  TAtlasIdeNavigation.GoToLocation(mFileName, mPoint.Line,
    FParts.Plan.ReturnColumn(TAtlasEditorBuffer.LineText(mView, mPoint.Line + 1)));
  FParts.Points.Caret(mFileName, mPoint.Line);
end;

procedure TAtlasIdeSectionJumps.Track(const AView: IOTAEditView; const AFileName: string; ALine: Integer);
var
  mKey: string;
  mCount, mKnown, mAnchor: Integer;
begin
  if FParts.Points.Count = 0 then
  begin
    FLineCounts.Clear;
    Exit;
  end;
  mKey := TPathKeys.KeyOf(AFileName);
  mCount := AView.Buffer.GetLinesInBuffer;
  if FLineCounts.TryGetValue(mKey, mKnown) and (mKnown <> mCount) then
  begin
    // Eingefügt bzw. gelöscht wurde an der Cursorstelle vor oder nach der Änderung.
    mAnchor := FParts.Plan.ShiftAnchor(ALine, TPathKeys.Same(FLastFile, AFileName), FLastLine);
    FParts.Points.LinesChanged(AFileName, mAnchor, mCount - mKnown);
  end;
  FLineCounts.AddOrSetValue(mKey, mCount);
  FParts.Points.Caret(AFileName, ALine);
  FLastFile := AFileName;
  FLastLine := ALine;
end;

procedure TAtlasIdeSectionJumps.ForgetClosedFiles;
var
  mServices: IOTAModuleServices;
  mFiles: TArray<string>;
  mIndex: Integer;
begin
  if (FParts.Points.Count = 0) or not Supports(BorlandIDEServices, IOTAModuleServices, mServices) then
  begin
    Exit;
  end;
  mFiles := nil;
  for mIndex := 0 to mServices.ModuleCount - 1 do
  begin
    mFiles := mFiles + [mServices.Modules[mIndex].FileName];
  end;
  FParts.Points.KeepOnly(mFiles);
end;

end.
