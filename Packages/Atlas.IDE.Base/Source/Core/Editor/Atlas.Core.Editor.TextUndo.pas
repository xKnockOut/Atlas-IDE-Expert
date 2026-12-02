unit Atlas.Core.Editor.TextUndo;

// „Strg+Z nur für Textänderungen“ (#3412), ohne Fenster und ohne Open Tools API: Der Rückgängig-Puffer der IDE
// enthält auch reine Cursorsprünge. Ist editor.undoSingleStep an, nimmt Atlas an einem Puffer so viele Schritte zurück
// (bzw. stellt sie wieder her), bis sich der Text geändert hat. Den Editorteil hat Atlas.IDE.Editor.TextUndo.

interface

uses
  System.SysUtils;

type
  /// <summary>Puffer, an dem zurückgenommen wird; im Editor der IOTAEditBuffer, in Tests eine Attrappe.</summary>
  IAtlasTextUndoSurface = interface
    ['{3C8A61D2-4F0B-4B7E-A5D9-1E62C7B04F83}']
    /// <summary>Ganzer Text des Puffers.</summary>
    function Text: string;
    /// <summary>Einen Schritt zurücknehmen (ARedo False) bzw. wiederherstellen; False, wenn es keinen mehr gibt.
    /// </summary>
    function Step(ARedo: Boolean): Boolean;
  end;

  /// <summary>Ergebnis eines Tastendrucks.</summary>
  TAtlasTextUndoResult = record
    /// <summary>Schritte der IDE, die zurückgenommen bzw. wiederhergestellt wurden.</summary>
    Steps: Integer;
    /// <summary>Der Text hat sich dabei geändert.</summary>
    Changed: Boolean;
  end;

  TAtlasTextUndoSteps = record
  public
    /// <summary>Puffer aus zwei Methodenreferenzen: AText liefert den ganzen Text, AStep nimmt einen Schritt zurück
    /// (Argument False) bzw. stellt ihn wieder her und meldet False, wenn es keinen mehr gibt.</summary>
    class function Surface(const AText: TFunc<string>;
      const AStep: TFunc<Boolean, Boolean>): IAtlasTextUndoSurface; static;
    /// <summary>Schritte an ASurface, bis sich der Text geändert hat, höchstens AMaxSteps.</summary>
    class function Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean;
      AMaxSteps: Integer): TAtlasTextUndoResult; static;
  end;

implementation

type
  /// <summary>IAtlasTextUndoSurface über Methodenreferenzen.</summary>
  TCallbackSurface = class(TInterfacedObject, IAtlasTextUndoSurface)
  private
    FText: TFunc<string>;
    FStep: TFunc<Boolean, Boolean>;
  public
    constructor Create(const AText: TFunc<string>; const AStep: TFunc<Boolean, Boolean>);
    function Text: string;
    function Step(ARedo: Boolean): Boolean;
  end;

{ TCallbackSurface }

constructor TCallbackSurface.Create(const AText: TFunc<string>; const AStep: TFunc<Boolean, Boolean>);
begin
  inherited Create;
  FText := AText;
  FStep := AStep;
end;

function TCallbackSurface.Text: string;
begin
  Result := FText();
end;

function TCallbackSurface.Step(ARedo: Boolean): Boolean;
begin
  Result := FStep(ARedo);
end;

{ TAtlasTextUndoSteps }

class function TAtlasTextUndoSteps.Surface(const AText: TFunc<string>;
  const AStep: TFunc<Boolean, Boolean>): IAtlasTextUndoSurface;
begin
  Result := TCallbackSurface.Create(AText, AStep);
end;


class function TAtlasTextUndoSteps.Run(const ASurface: IAtlasTextUndoSurface; ARedo: Boolean;
  AMaxSteps: Integer): TAtlasTextUndoResult;
var
  mBefore: string;
begin
  Result := Default(TAtlasTextUndoResult);
  if ASurface = nil then
  begin
    Exit;
  end;
  mBefore := ASurface.Text;
  while (Result.Steps < AMaxSteps) and ASurface.Step(ARedo) do
  begin
    Inc(Result.Steps);
    if ASurface.Text <> mBefore then
    begin
      Result.Changed := True;
      Break;
    end;
  end;
end;

end.
