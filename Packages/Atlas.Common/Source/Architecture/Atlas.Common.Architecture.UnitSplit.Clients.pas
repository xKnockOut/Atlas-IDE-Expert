unit Atlas.Common.Architecture.UnitSplit.Clients;

// Unit aufteilen (#2154, Stufe 2): uses der Units, die die Ausgangsunit einbinden. Verwendet eine solche Unit einen
// Namen, der aus dem interface der Ausgangsunit in eine neue Unit gewandert ist, kommt die neue Unit in dieselbe
// uses-Liste wie die Ausgangsunit (Atlas.Common.Pascal.UsesEdits.AddUnit). Gezählt werden Bezeichner ohne Punkt
// davor; qualifizierte Verweise (Ausgangsunit.Name) bleiben unverändert.

interface

uses
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Architecture.UnitSplit.Writer;

type
  TUnitSplitClients = class
  public
    /// <summary>Edits für die Unit mit den Token ATokens, die AUnitName einbindet: die neuen Units aus AFiles,
    /// deren Namen (Declared) sie verwendet und noch nicht einbindet. False ohne Änderung.</summary>
    class function Edits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
      const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
      static;
    /// <summary>Wie Edits, aber mit allen neuen Units, die die Unit noch nicht einbindet, auch ohne dass sie einen
    /// ihrer Namen verwendet (Testunits der Ausgangsunit: die Regel unit-without-test prüft die uses).</summary>
    class function EditsAll(const ATokens: TArray<TPascalToken>; const AUnitName: string;
      const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  Atlas.Common.Pascal.UsesClauses,
  Atlas.Common.Pascal.UsesEdits;

function Includes(const AClauses: TArray<TUsesClauseInfo>; const AUnitName: string; out AClause: Integer): Boolean;
var
  mIndex: Integer;
  mName: string;
begin
  for mIndex := 0 to High(AClauses) do
  begin
    for mName in AClauses[mIndex].Names do
    begin
      if SameText(mName, AUnitName) then
      begin
        AClause := mIndex;
        Exit(True);
      end;
    end;
  end;
  AClause := -1;
  Result := False;
end;

function UsesAny(ANames: TDictionary<string, Boolean>; const ADeclared: TArray<string>): Boolean;
var
  mName: string;
begin
  for mName in ADeclared do
  begin
    if ANames.ContainsKey(LowerCase(mName)) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TUnitSplitClients }

function CollectEdits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; AOnlyUsed: Boolean;
  out AEdits: TArray<TTextEdit>): Boolean;
var
  mClauses: TArray<TUsesClauseInfo>;
  mClause, mOther: Integer;
  mNames: TDictionary<string, Boolean>;
  mFile: TUnitSplitFile;
  mEdit: TTextEdit;
begin
  AEdits := nil;
  mClauses := TPascalUses.Clauses(ATokens);
  if not Includes(mClauses, AUnitName, mClause) then
  begin
    Exit(False);
  end;
  mNames := TPascalUsesEdits.NamesWithoutDot(ATokens, 0, High(ATokens));
  try
    for mFile in AFiles do
    begin
      if mFile.Keeps or Includes(mClauses, mFile.UnitName, mOther) or
        (AOnlyUsed and not UsesAny(mNames, mFile.Declared)) then
      begin
        Continue;
      end;
      if not TPascalUsesEdits.AddUnit(ATokens, ATokens[mClauses[mClause].UsesIndex].Offset, mFile.UnitName,
        ALineBreak, mEdit) then
      begin
        Continue;
      end;
      // Alle Einträge gehen vor dasselbe Semikolon: ein Edit mit den Texten hintereinander.
      if Length(AEdits) = 0 then
      begin
        AEdits := [mEdit];
      end
      else
      begin
        AEdits[0].NewText := AEdits[0].NewText + mEdit.NewText;
      end;
    end;
  finally
    mNames.Free;
  end;
  Result := Length(AEdits) > 0;
end;

class function TUnitSplitClients.Edits(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := CollectEdits(ATokens, AUnitName, AFiles, ALineBreak, True, AEdits);
end;

class function TUnitSplitClients.EditsAll(const ATokens: TArray<TPascalToken>; const AUnitName: string;
  const AFiles: TArray<TUnitSplitFile>; const ALineBreak: string; out AEdits: TArray<TTextEdit>): Boolean;
begin
  Result := CollectEdits(ATokens, AUnitName, AFiles, ALineBreak, False, AEdits);
end;

end.
