/// <summary>„Rückgängig“ im Fenster „Projektänderungen“ (#561): nimmt eine Änderung je Ebene zurück.</summary>
/// <remarks>Welchen Wert eine Ebene bekommt, sagt IAtlasProjectChangesLogic.UndoValue; gelesen und gesetzt wird über
/// Methodenreferenzen (Projektoptionen der IDE).</remarks>
unit Atlas.IDE.Build.ProjectChanges.Providers.Undo;

interface

uses
  Atlas.IDE.Build.ProjectChanges.Contract;

type
  /// <summary>Nimmt Änderungen über alle betroffenen Ebenen zurück.</summary>
  TAtlasProjectUndo = class(TInterfacedObject, IAtlasProjectUndo)
  private
    FLogic: IAtlasProjectChangesLogic;
    FRead: TAtlasProjectOwnValue;
    FWrite: TAtlasProjectSetOwnValue;
    /// <summary>Nimmt AChange auf der Ebene ASite zurück; False, wenn dort nichts zum Zurücknehmen ist oder das Setzen
    /// scheitert.</summary>
    function UndoSite(const AProject: string; const AChange: TAtlasProjectChange;
      const ASite: TAtlasProjectChangeSite): Boolean;
  public
    /// <summary>ALogic rechnet den neuen Wert, ARead und AWrite greifen auf die Projektoptionen zu.</summary>
    constructor Create(const ALogic: IAtlasProjectChangesLogic; const ARead: TAtlasProjectOwnValue;
      const AWrite: TAtlasProjectSetOwnValue);
    /// <inheritdoc/>
    function Undo(const AProject: string; const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome;
  end;

implementation

{ TAtlasProjectUndo }

constructor TAtlasProjectUndo.Create(const ALogic: IAtlasProjectChangesLogic; const ARead: TAtlasProjectOwnValue;
  const AWrite: TAtlasProjectSetOwnValue);
begin
  inherited Create;
  FLogic := ALogic;
  FRead := ARead;
  FWrite := AWrite;
end;

function TAtlasProjectUndo.UndoSite(const AProject: string; const AChange: TAtlasProjectChange;
  const ASite: TAtlasProjectChangeSite): Boolean;
var
  mCurrent, mNew: string;
begin
  Result := FRead(AProject, ASite, AChange.Option, mCurrent) and FLogic.UndoValue(AChange, mCurrent, mNew) and
    FWrite(AProject, ASite, AChange.Option, mNew);
end;

function TAtlasProjectUndo.Undo(const AProject: string;
  const AChange: TAtlasProjectChange): TAtlasProjectUndoOutcome;
var
  mSite: TAtlasProjectChangeSite;
  mDone, mFailed: Integer;
begin
  mDone := 0;
  mFailed := 0;
  for mSite in AChange.Sites do
  begin
    if UndoSite(AProject, AChange, mSite) then
    begin
      Inc(mDone);
    end
    else
    begin
      Inc(mFailed);
    end;
  end;
  Result := TAtlasProjectUndoOutcome.Unavailable;
  if mDone > 0 then
  begin
    Result := TAtlasProjectUndoOutcome.Done;
    if mFailed > 0 then
    begin
      Result := TAtlasProjectUndoOutcome.Partial;
    end;
  end;
end;

end.
