/// <summary>„Strg+Z nimmt zuerst nur die Einrückung zurück“, ohne Fenster und ohne Open Tools API.</summary>
/// <remarks>
/// „Strg+Z nimmt zuerst nur die Einrückung zurück“ (#3325), ohne Fenster und ohne Open Tools API.
/// - Remember: Atlas hat nach Enter den Text ABefore (mit dem Zeilenumbruch der IDE) zu AAfter geändert.
/// - Das erste Strg+Z danach (Text noch AAfter) nimmt Schritte der IDE zurück, bis sich der Text ändert; reine
///   Cursorsprünge davor überspringt es. Steht danach ABefore da, ist es fertig.
/// - Hat die IDE die Einrückung mit dem Zeilenumbruch zu einem Schritt zusammengelegt („Gruppiertes Rückgängig“),
///   steht danach der Text vor Enter da. Dann stellt Atlas den Schritt wieder her und schreibt selbst ABefore als
///   eigenen Schritt. Das nächste Strg+Z (Text noch ABefore) nimmt diesen und den zusammengelegten Schritt zurück:
///   Danach steht wieder der Text vor Enter da, wie ohne Atlas.
/// - Jede andere Änderung dazwischen beendet das; die Taste geht dann an die IDE.</remarks>
unit Atlas.IDE.Editor.Typing.IndentUndo;

interface

uses
  Atlas.IDE.Editor.Typing.Contract.IndentUndo;

type
  TAtlasIndentUndo = class(TInterfacedObject, IAtlasIndentUndo)
  public const
    /// <summary>Höchstens so viele Schritte der IDE je Tastendruck.</summary>
    cMaxSteps = 50;
  private
    FFileName: string;
    FBefore: string;
    FAfter: string;
    /// <summary>Text vor Enter; nur gesetzt, nachdem Atlas einen zusammengelegten Schritt getrennt hat.</summary>
    FOrigin: string;
    FActive: Boolean;
    FSplit: Boolean;
    /// <summary>Erstes Strg+Z: bis zur ersten Textänderung; bei zusammengelegtem Schritt trennen.</summary>
    function UndoIndent(const ASurface: IAtlasIndentUndoSurface): Boolean;
    /// <summary>Zweites Strg+Z nach dem Trennen: zurück bis zum Text vor Enter.</summary>
    function UndoSplit(const ASurface: IAtlasIndentUndoSurface): Boolean;
  public
    /// <inheritdoc/>
    procedure Remember(const AFileName, ABefore, AAfter: string);
    /// <inheritdoc/>
    procedure Forget;
    /// <inheritdoc/>
    function Pending(const AFileName: string): Boolean;
    /// <inheritdoc/>
    function Undo(const AFileName: string; const ASurface: IAtlasIndentUndoSurface): Boolean;
    /// <summary>Schritte an ASurface (ARedo: wiederherstellen), bis der Text ATarget ist (AUntilChange False) bzw.
    /// sich gegenüber ATarget geändert hat (AUntilChange True); höchstens cMaxSteps. Zahl der Schritte.</summary>
    class function StepTo(const ASurface: IAtlasIndentUndoSurface; ARedo: Boolean; const ATarget: string;
      AUntilChange: Boolean): Integer; static;
    /// <summary>Neue Instanz als Vertrag.</summary>
    class function New: IAtlasIndentUndo; static;
  end;

implementation

uses
  System.SysUtils;

{ TAtlasIndentUndo }

class function TAtlasIndentUndo.New: IAtlasIndentUndo;
begin
  Result := TAtlasIndentUndo.Create;
end;

procedure TAtlasIndentUndo.Remember(const AFileName, ABefore, AAfter: string);
begin
  Forget;
  if ABefore = AAfter then
  begin
    Exit;
  end;
  FFileName := AFileName;
  FBefore := ABefore;
  FAfter := AAfter;
  FActive := True;
end;

procedure TAtlasIndentUndo.Forget;
begin
  FActive := False;
  FSplit := False;
  FFileName := '';
  FBefore := '';
  FAfter := '';
  FOrigin := '';
end;

function TAtlasIndentUndo.Pending(const AFileName: string): Boolean;
begin
  Result := FActive and SameFileName(FFileName, AFileName);
end;

class function TAtlasIndentUndo.StepTo(const ASurface: IAtlasIndentUndoSurface; ARedo: Boolean;
  const ATarget: string; AUntilChange: Boolean): Integer;
begin
  Result := 0;
  while (Result < cMaxSteps) and ((ASurface.Text <> ATarget) <> AUntilChange) and ASurface.Step(ARedo) do
  begin
    Inc(Result);
  end;
end;

function TAtlasIndentUndo.Undo(const AFileName: string; const ASurface: IAtlasIndentUndoSurface): Boolean;
var
  mExpected: string;
begin
  Result := False;
  if (ASurface = nil) or not Pending(AFileName) then
  begin
    Exit;
  end;
  mExpected := FAfter;
  if FSplit then
  begin
    mExpected := FBefore;
  end;
  // Dazwischen geändert: nicht mehr die Einrückung von Atlas, die Taste gehört der IDE.
  if ASurface.Text <> mExpected then
  begin
    Forget;
    Exit;
  end;
  if FSplit then
  begin
    Result := UndoSplit(ASurface);
  end
  else
  begin
    Result := UndoIndent(ASurface);
  end;
end;

function TAtlasIndentUndo.UndoIndent(const ASurface: IAtlasIndentUndoSurface): Boolean;
var
  mNow: string;
begin
  Result := StepTo(ASurface, False, FAfter, True) > 0;
  mNow := ASurface.Text;
  if not Result or (mNow = FBefore) or (mNow = FAfter) then
  begin
    Forget;
    Exit;
  end;
  // Zusammengelegt: Schritt wiederherstellen und die Einrückung als eigenen Schritt zurücknehmen.
  StepTo(ASurface, True, FAfter, False);
  if ASurface.Text <> FAfter then
  begin
    Forget;
    Exit;
  end;
  FOrigin := mNow;
  ASurface.Replace(FAfter, FBefore);
  FSplit := True;
end;

function TAtlasIndentUndo.UndoSplit(const ASurface: IAtlasIndentUndoSurface): Boolean;
begin
  Result := StepTo(ASurface, False, FOrigin, False) > 0;
  Forget;
end;

end.
