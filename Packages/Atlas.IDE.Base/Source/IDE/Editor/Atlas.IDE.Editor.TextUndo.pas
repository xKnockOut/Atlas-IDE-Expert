unit Atlas.IDE.Editor.TextUndo;

// „Strg+Z nur für Textänderungen“ (#3412) im Editor: Strg+Z bzw. Umschalt+Strg+Z rufen TryUndo bzw. TryRedo. Ist
// editor.undoSingleStep an, nimmt Atlas am Puffer der obersten Ansicht (IOTAEditBuffer.Undo/Redo) so viele Schritte
// zurück, bis sich der Text geändert hat (Atlas.Core.Editor.TextUndo), höchstens cMaxSteps; reine Cursorsprünge der IDE
// überspringt das. Aus, im Formular-Designer, ohne Ansicht oder während eine andere Bearbeitungshilfe läuft
// (ABusy: Vervollständigung, Platzhalter, mehrere Einfügemarken, Mitziehen) bleibt die Taste der IDE. Nur im
// Hauptthread.

interface

uses
  System.SysUtils;

type
  TAtlasIdeTextUndo = class
  public const
    /// <summary>Höchstens so viele Schritte der IDE je Tastendruck.</summary>
    cMaxSteps = 200;
  private class var
    FInstalled: Boolean;
    FBusy: TFunc<Boolean>;
  private
    class function Attempt(ARedo: Boolean): Boolean; static;
  public
    /// <summary>Anmelden (ABusy: andere Bearbeitungshilfe läuft).</summary>
    class procedure Install(const ABusy: TFunc<Boolean>); static;
    /// <summary>Abmelden; danach bleibt jede Taste der IDE.</summary>
    class procedure Uninstall; static;
    /// <summary>editor.undoSingleStep an?</summary>
    class function Enabled: Boolean; static;
    /// <summary>Strg+Z: True, wenn Atlas zurückgenommen hat; False gibt die Taste an die IDE.</summary>
    class function TryUndo: Boolean; static;
    /// <summary>Umschalt+Strg+Z: wie TryUndo, wiederherstellen.</summary>
    class function TryRedo: Boolean; static;
  end;

implementation

uses
  ToolsAPI,
  Atlas.Core.Editor.TextUndo,
  Atlas.IDE.Foundation.Settings,
  Atlas.ToolsApi.Editor.Buffer,
  Atlas.ToolsApi.Editor.Refresh;

/// <summary>Puffer der IDE als Fläche für TAtlasTextUndoSteps.</summary>
function BufferSurface(const ABuffer: IOTAEditBuffer): IAtlasTextUndoSurface;
begin
  Result := TAtlasTextUndoSteps.Surface(
    function: string
    begin
      Result := TAtlasEditorBuffer.Text(ABuffer);
    end,
    function(ARedo: Boolean): Boolean
    begin
      if ARedo then
      begin
        Result := ABuffer.Redo;
      end
      else
      begin
        Result := ABuffer.Undo;
      end;
    end);
end;

{ TAtlasIdeTextUndo }

class procedure TAtlasIdeTextUndo.Install(const ABusy: TFunc<Boolean>);
begin
  FInstalled := True;
  FBusy := ABusy;
end;

class procedure TAtlasIdeTextUndo.Uninstall;
begin
  FBusy := nil;
  FInstalled := False;
end;

class function TAtlasIdeTextUndo.Enabled: Boolean;
begin
  Result := TAtlasIdeSettings.Current.UndoSingleStep;
end;

class function TAtlasIdeTextUndo.TryUndo: Boolean;
begin
  Result := Attempt(False);
end;

class function TAtlasIdeTextUndo.TryRedo: Boolean;
begin
  Result := Attempt(True);
end;

class function TAtlasIdeTextUndo.Attempt(ARedo: Boolean): Boolean;
var
  mView: IOTAEditView;
  mSurface: IAtlasTextUndoSurface;
  mResult: TAtlasTextUndoResult;
begin
  Result := False;
  if not FInstalled or not Enabled or (Assigned(FBusy) and FBusy()) or TAtlasEditorBuffer.FormEditorInFront then
  begin
    Exit;
  end;
  mView := TAtlasEditorBuffer.TopSourceView;
  if (mView = nil) or mView.Buffer.IsReadOnly then
  begin
    Exit;
  end;
  mSurface := BufferSurface(mView.Buffer);
  mResult := TAtlasTextUndoSteps.Run(mSurface, ARedo, cMaxSteps);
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
