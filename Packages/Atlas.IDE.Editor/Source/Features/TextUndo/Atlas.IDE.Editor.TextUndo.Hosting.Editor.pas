/// <summary>„Strg+Z nur für Textänderungen“ im Editor: Strg+Z und Umschalt+Strg+Z am Puffer der obersten
/// Ansicht.</summary>
/// <remarks>
/// „Strg+Z nur für Textänderungen“ (#3412) im Editor: Strg+Z bzw. Umschalt+Strg+Z rufen TryUndo bzw. TryRedo. Ist
/// editor.undoSingleStep an, nimmt Atlas am Puffer der obersten Ansicht (IOTAEditBuffer.Undo/Redo) so viele Schritte
/// zurück, bis sich der Text geändert hat (IAtlasTextUndoRules), höchstens cMaxSteps; reine Cursorsprünge der IDE
/// überspringt das. Aus, im Formular-Designer, ohne Ansicht oder während eine andere Bearbeitungshilfe läuft
/// (ABusy: Vervollständigung, Platzhalter, mehrere Einfügemarken, Mitziehen) bleibt die Taste der IDE. Nur im
/// Hauptthread.</remarks>
unit Atlas.IDE.Editor.TextUndo.Hosting.Editor;

interface

uses
  System.SysUtils,
  Atlas.IDE.Editor.TextUndo.Contract;

type
  /// <summary>Strg+Z und Umschalt+Strg+Z am Puffer der obersten Ansicht.</summary>
  TAtlasIdeTextUndo = class
  public const
    /// <summary>Höchstens so viele Schritte der IDE je Tastendruck.</summary>
    cMaxSteps = 200;
  private
    FRules: IAtlasTextUndoRules;
    FBusy: TFunc<Boolean>;
    /// <summary>Zurücknehmen bzw. wiederherstellen (ARedo), bis sich der Text geändert hat; False gibt die Taste an die
    /// IDE.</summary>
    function Attempt(ARedo: Boolean): Boolean;
  public
    /// <summary>ARules: Rechnung, ABusy: andere Bearbeitungshilfe läuft.</summary>
    constructor Create(const ARules: IAtlasTextUndoRules; const ABusy: TFunc<Boolean>);
    /// <summary>editor.undoSingleStep an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Strg+Z: True, wenn Atlas zurückgenommen hat; False gibt die Taste an die IDE.</summary>
    function TryUndo: Boolean;
    /// <summary>Umschalt+Strg+Z: wie TryUndo, wiederherstellen.</summary>
    function TryRedo: Boolean;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Plugin.Settings.Access,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh;

type
  /// <summary>Puffer der IDE als IAtlasTextUndoSurface.</summary>
  TBufferSurface = class(TInterfacedObject, IAtlasTextUndoSurface)
  private
    FBuffer: IOTAEditBuffer;
  public
    constructor Create(const ABuffer: IOTAEditBuffer);
    function Text: string;
    function Step(ARedo: Boolean): Boolean;
  end;

{ TBufferSurface }

constructor TBufferSurface.Create(const ABuffer: IOTAEditBuffer);
begin
  inherited Create;
  FBuffer := ABuffer;
end;

function TBufferSurface.Text: string;
begin
  Result := TAtlasEditorBuffer.Text(FBuffer);
end;

function TBufferSurface.Step(ARedo: Boolean): Boolean;
begin
  if ARedo then
  begin
    Result := FBuffer.Redo;
  end
  else
  begin
    Result := FBuffer.Undo;
  end;
end;

{ TAtlasIdeTextUndo }

constructor TAtlasIdeTextUndo.Create(const ARules: IAtlasTextUndoRules; const ABusy: TFunc<Boolean>);
begin
  inherited Create;
  FRules := ARules;
  FBusy := ABusy;
end;

class function TAtlasIdeTextUndo.Enabled: Boolean;
begin
  Result := TAtlasSettings.Current.UndoSingleStep;
end;

function TAtlasIdeTextUndo.TryUndo: Boolean;
begin
  Result := Attempt(False);
end;

function TAtlasIdeTextUndo.TryRedo: Boolean;
begin
  Result := Attempt(True);
end;

function TAtlasIdeTextUndo.Attempt(ARedo: Boolean): Boolean;
var
  mView: IOTAEditView;
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  Result := False;
  if (FRules = nil) or not Enabled or (Assigned(FBusy) and FBusy()) or TAtlasEditorBuffer.FormEditorInFront then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  mSurface := TBufferSurface.Create(mView.Buffer);
  mResult := FRules.Run(mSurface, ARedo, cMaxSteps);
  // Nichts zurückzunehmen: Die IDE darf die Taste wie gewohnt behandeln (sie tut dann ebenfalls nichts).
  Result := mResult.Steps > 0;
  if mResult.Changed then
  begin
    mView.MoveViewToCursor;
    // Nur ungültig machen, nicht gleich zeichnen: Ein Paint hier ließ die Zeichenteile (Klammerpaare analysieren
    // die ganze Datei neu) noch im Tastendruck laufen, rund 44 ms (#3431). Die IDE zeichnet wie nach jeder Eingabe.
    TAtlasIdeEditorRefresh.InvalidateCurrent;
  end;
end;

end.
