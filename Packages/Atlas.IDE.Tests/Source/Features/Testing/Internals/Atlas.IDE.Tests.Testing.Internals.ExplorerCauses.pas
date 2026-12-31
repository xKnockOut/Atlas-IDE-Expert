/// <summary>Ansicht „Nach Ursache“ im Fenster „Atlas-Tests“: Kernfunktionen mit Einstellung, Texten und Sprungziel
/// verbunden.</summary>
/// <remarks>
/// Ansicht „Nach Ursache“ im Fenster „Atlas-Tests“ (#2402, tests.groupByCause): verbindet die Kernfunktionen
/// (Testing.Internals.Causes und .CauseView) mit der Einstellung, den Texten des Moduls und dem Ziel eines
/// Doppelklicks auf die Kopfzeile. Ohne Fehlschlag, bei der Einstellung aus oder ohne Lauf zeigt das Fenster die
/// Ansicht nach Unit. Nur im Hauptthread.</remarks>
unit Atlas.IDE.Tests.Testing.Internals.ExplorerCauses;

interface

uses
  System.SysUtils,
  Atlas.Text.TestResults,
  Atlas.IDE.Tests.Testing.Contract.Explorer,
  Atlas.IDE.Tests.Testing.Internals.Explorer;

type
  TAtlasIdeExplorerCauses = class
  public
    /// <summary>Schaltet tests.groupByCause um; die Wahl bleibt in den Einstellungen.</summary>
    class procedure Toggle; static;
    /// <summary>Zeilen des Baums: nach Ursache (Kopfzeilen mit TAtlasTestCauseNode), wenn tests.groupByCause an ist
    /// und ACases Fehlschläge enthält, sonst nach Unit. ARefs sind die Units des Testprojekts für die Stapelzeilen.
    /// </summary>
    class function Rows(const ANodes: TArray<TAtlasTestNode>; const AVisible: TArray<Boolean>;
      const AUnits: TArray<TAtlasTestUnitInput>; const ACases: TArray<TTestCaseResult>;
      const ARefs: TArray<TAtlasTestUnitRef>; const ARowTexts: TAtlasTestRowTexts): TArray<TAtlasTestRow>; static;
    /// <summary>Stelle der Kopfzeile ANode (Datei und Zeile 0-basiert); False, wenn ANode keine Kopfzeile ist oder die
    /// Ursache keine eigene Stapelzeile hat.</summary>
    class function Place(ANode: Integer; const ACases: TArray<TTestCaseResult>; const ARefs: TArray<TAtlasTestUnitRef>;
      out AFileName: string; out ALine: Integer): Boolean; static;
    /// <summary>Knoten, dessen Einzelheiten zu ANode gehören: bei einer Kopfzeile ihr erster Test (-1 ohne), sonst
    /// ANode selbst.</summary>
    class function Representative(ANode: Integer; const ANodes: TArray<TAtlasTestNode>;
      const ACases: TArray<TTestCaseResult>; const ARefs: TArray<TAtlasTestUnitRef>): Integer; static;
  end;

implementation

uses
  System.Math,
  Atlas.IDE.Tests.Testing.Internals.Causes,
  Atlas.IDE.Tests.Testing.Internals.CauseView,
  Atlas.IDE.Tests.Testing.Internals.Settings,
  Atlas.IDE.Tests.Testing.Internals.Texts;

class procedure TAtlasIdeExplorerCauses.Toggle;
var
  mNext: TAtlasTestingValues;
begin
  mNext := TAtlasTestingSettings.Stored;
  mNext.TestsGroupByCause := not mNext.TestsGroupByCause;
  TAtlasTestingSettings.Update(mNext);
end;

/// <summary>Texte der Kopfzeilen aus den Texten des Moduls.</summary>
function HeaderTexts: TAtlasTestCauseTexts;
begin
  Result := Default(TAtlasTestCauseTexts);
  Result.One := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerCauseOne);
  Result.Many := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerCauseMany);
  Result.Header := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerCauseHeader);
  Result.Place := TAtlasTestsStrings.Text(TAtlasTestsTextId.ExplorerCausePlace);
end;

/// <summary>Die Ursachen der Fehlschläge in ACases; leer, wenn tests.groupByCause aus ist.</summary>
function CausesOf(const ACases: TArray<TTestCaseResult>; const ARefs: TArray<TAtlasTestUnitRef>):
  TArray<TAtlasTestCause>;
begin
  Result := nil;
  if TAtlasTestingSettings.Current.TestsGroupByCause then
  begin
    Result := TAtlasTestCauses.Group(ACases, ARefs);
  end;
end;

class function TAtlasIdeExplorerCauses.Rows(const ANodes: TArray<TAtlasTestNode>; const AVisible: TArray<Boolean>;
  const AUnits: TArray<TAtlasTestUnitInput>; const ACases: TArray<TTestCaseResult>;
  const ARefs: TArray<TAtlasTestUnitRef>; const ARowTexts: TAtlasTestRowTexts): TArray<TAtlasTestRow>;
var
  mCauses: TArray<TAtlasTestCause>;
begin
  mCauses := CausesOf(ACases, ARefs);
  if mCauses = nil then
  begin
    Result := TAtlasTestExplorer.Rows(ANodes, AVisible, ARowTexts);
    Exit;
  end;
  Result := TAtlasTestCauseView.Rows(ANodes, AVisible, AUnits, mCauses, ARowTexts, HeaderTexts);
end;

class function TAtlasIdeExplorerCauses.Place(ANode: Integer; const ACases: TArray<TTestCaseResult>;
  const ARefs: TArray<TAtlasTestUnitRef>; out AFileName: string; out ALine: Integer): Boolean;
var
  mCauses: TArray<TAtlasTestCause>;
  mCause: Integer;
begin
  AFileName := '';
  ALine := 0;
  Result := False;
  if not TAtlasTestCauseNode.IsCause(ANode) then
  begin
    Exit;
  end;
  mCauses := CausesOf(ACases, ARefs);
  mCause := TAtlasTestCauseNode.IndexOf(ANode);
  Result := (mCause <= High(mCauses)) and (mCauses[mCause].FileName <> '');
  if Result then
  begin
    AFileName := mCauses[mCause].FileName;
    ALine := Max(mCauses[mCause].Line, 0);
  end;
end;

class function TAtlasIdeExplorerCauses.Representative(ANode: Integer; const ANodes: TArray<TAtlasTestNode>;
  const ACases: TArray<TTestCaseResult>; const ARefs: TArray<TAtlasTestUnitRef>): Integer;
var
  mCauses: TArray<TAtlasTestCause>;
  mCause: Integer;
  mMembers: TArray<Integer>;
begin
  Result := ANode;
  if not TAtlasTestCauseNode.IsCause(ANode) then
  begin
    Exit;
  end;
  Result := -1;
  mCauses := CausesOf(ACases, ARefs);
  mCause := TAtlasTestCauseNode.IndexOf(ANode);
  if mCause <= High(mCauses) then
  begin
    mMembers := TAtlasTestCauseView.Members(ANodes, mCauses[mCause]);
    if mMembers <> nil then
    begin
      Result := mMembers[0];
    end;
  end;
end;

end.
