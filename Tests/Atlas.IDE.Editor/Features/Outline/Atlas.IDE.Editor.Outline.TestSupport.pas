unit Atlas.IDE.Editor.Outline.TestSupport;

// Gemeinsame Hilfe der Tests zu den geänderten Mitgliedern der Gliederung (#2576): Änderungsmarken eines Vergleichs,
// wie das Modul Versionsverwaltung sie liefert, und ein Puffer mit seinem früheren Stand.

interface

uses
  Atlas.Plugin.Editor.Contract,
  Atlas.Plugin.Outline.Contract,
  Atlas.IDE.Base.Foundation.LineChanges,
  Atlas.IDE.Editor.Outline.Contract.Changes,
  Atlas.IDE.Editor.Outline.Contract.Plans;

const
  /// <summary>Unit mit Typen, Überladungen, lokaler Routine und Rümpfen; hinter jeder Zeile ihre Nummer.</summary>
  cKasseCode =
    'unit U;'#10 +                          // 0
    'interface'#10 +                        // 1
    'type'#10 +                             // 2
    '  TKasse = class'#10 +                 // 3
    '  private'#10 +                        // 4
    '    FSumme: Integer;'#10 +             // 5
    '    FStand: Integer;'#10 +             // 6
    '    type'#10 +                         // 7
    '      TPosten = record'#10 +           // 8
    '        Name: string;'#10 +            // 9
    '        Preis: Integer;'#10 +          // 10
    '        Menge: Integer;'#10 +          // 11
    '      end;'#10 +                       // 12
    '  public'#10 +                         // 13
    '    procedure Buchen(A: Integer;'#10 + // 14
    '      B: Integer;'#10 +                // 15
    '      C: Integer); overload;'#10 +     // 16
    '    procedure Buchen; overload;'#10 +  // 17
    '    procedure Leeren;'#10 +            // 18
    '  end;'#10 +                           // 19
    '  TArt = (aBar, aKarte);'#10 +         // 20
    'procedure Starten;'#10 +               // 21
    'implementation'#10 +                   // 22
    'procedure TKasse.Buchen(A: Integer; B: Integer; C: Integer);'#10 + // 23
    'begin'#10 +                            // 24
    '  FSumme := A;'#10 +                   // 25
    '  FStand := B;'#10 +                   // 26
    'end;'#10 +                             // 27
    #10 +                                   // 28
    'procedure TKasse.Buchen;'#10 +         // 29
    '  procedure Runden;'#10 +              // 30
    '  begin'#10 +                          // 31
    '  end;'#10 +                           // 32
    'begin'#10 +                            // 33
    '  Runden;'#10 +                        // 34
    'end;'#10 +                             // 35
    #10 +                                   // 36
    'procedure TKasse.Leeren;'#10 +         // 37
    'begin'#10 +                            // 38
    'end;'#10 +                             // 39
    #10 +                                   // 40
    'procedure Starten;'#10 +               // 41
    'begin'#10 +                            // 42
    'end;'#10 +                             // 43
    #10 +                                   // 44
    'procedure Helfen;'#10 +                // 45
    'begin'#10 +                            // 46
    'end;'#10 +                             // 47
    'end.';                                 // 48

type
  /// <summary>Puffer aus Gliederungstext und dem früheren Stand, der sich durch Einfügen, Ersetzen und Löschen ergibt.
  /// </summary>
  TOutlineBefore = record
    Old: string;
    New: string;
    /// <summary>Puffer cKasseCode, zunächst ohne Änderung.</summary>
    class function Source: TOutlineBefore; static;
    /// <summary>Beide Stände gleich ACode.</summary>
    class function Of_(const ACode: string): TOutlineBefore; static;
    /// <summary>AText kam im Puffer dazu: im früheren Stand fehlt es.</summary>
    function Added(const AText: string): TOutlineBefore;
    /// <summary>AText hieß im früheren Stand AOldText.</summary>
    function Was(const AText, AOldText: string): TOutlineBefore;
    /// <summary>Vor AText standen früher die Zeilen ALines.</summary>
    function DeletedBefore(const AText, ALines: string): TOutlineBefore;
    /// <summary>Knoten des Puffers.</summary>
    function Nodes: TAtlasOutlineNodes;
    /// <summary>Änderungen von Old nach New.</summary>
    function Changes: TAtlasLineChangeList;
    /// <summary>Zuordnung der Änderungen zu den Knoten.</summary>
    function Build: TAtlasOutlineChangeSet;
    /// <summary>Gezeigte Knoten mit Marke in Reihenfolge: „Name:neu“ bzw. „Name:geändert“, mit Komma.</summary>
    function Marks: string;
    /// <summary>Knoten mit eigener Änderung (Filter „Nur geänderte“), mit Komma.</summary>
    function Own: string;
    /// <summary>Hinweise auf Löschungen: „Typ:Zeilen“, mit Komma.</summary>
    function Deleted: string;
  end;

  /// <summary>Änderungsmarken mit einem festen Vergleich für eine Datei; alles andere bleibt ohne Wirkung.</summary>
  TFakeOutlineChanges = class(TInterfacedObject, IAtlasLineChangesLookup, IAtlasLineChanges)
  private
    FFileName: string;
    FChanges: TAtlasLineChangeList;
    FLineCount: Integer;
    FKnown: Boolean;
  public
    /// <summary>Vergleich von AOld nach ANew für AFileName ist fertig.</summary>
    procedure Compare(const AFileName, AOld, ANew: string);
    /// <summary>Kein Vergleich: Datei ohne Repository, Marken ausgeschaltet oder noch nicht geladen.</summary>
    procedure Forget;
    function Current: IAtlasLineChanges;
    function Enabled: Boolean;
    procedure GoToChange(AForward: Boolean);
    function Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList; out ALineCount: Integer): Boolean;
    function BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
    procedure RefreshBlameTip;
    procedure HideBlameTip;
    procedure BlameHooksChanged;
  end;

/// <summary>Rechnungen der Gliederung, wie die Composition sie dem Hosting gibt.</summary>
function OutlinePlans: IAtlasOutlinePlans;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework,
  Atlas.Text.Lines,
  Atlas.Plugin.Editor.LineChanges,
  Atlas.Plugin.Outline.TestSupport,
  Atlas.IDE.Editor.Outline.Internals.ChangePlan,
  Atlas.IDE.Editor.Outline.Providers.Plans;

function OutlinePlans: IAtlasOutlinePlans;
begin
  Result := TAtlasOutlinePlanProvider.Create;
end;

{ TOutlineBefore }

/// <summary>Der geprüfte Plan über seinen Vertrag.</summary>
function Plan: IAtlasOutlineChangePlan;
begin
  Result := TAtlasOutlineChangePlan.Create;
end;

class function TOutlineBefore.Source: TOutlineBefore;
begin
  Result := Of_(cKasseCode);
end;

class function TOutlineBefore.Of_(const ACode: string): TOutlineBefore;
begin
  Result.Old := ACode;
  Result.New := ACode;
end;

function TOutlineBefore.Added(const AText: string): TOutlineBefore;
begin
  Result := Was(AText, '');
end;

function TOutlineBefore.Was(const AText, AOldText: string): TOutlineBefore;
begin
  Assert.IsTrue(Pos(AText, Old) > 0, 'nicht im Quelltext: ' + AText);
  Result := Self;
  Result.Old := Old.Replace(AText, AOldText, []);
end;

function TOutlineBefore.DeletedBefore(const AText, ALines: string): TOutlineBefore;
begin
  Result := Was(AText, ALines + AText);
end;

function TOutlineBefore.Nodes: TAtlasOutlineNodes;
begin
  Result := TOutlineTest.NodesOf(New);
end;

function TOutlineBefore.Changes: TAtlasLineChangeList;
begin
  Result := Plan.Aligned(TAtlasLineChanges.Compute(TTextLines.SplitLines(Old),
    TTextLines.SplitLines(New)), TTextLines.SplitLines(New));
end;

function TOutlineBefore.Build: TAtlasOutlineChangeSet;
begin
  Result := Plan.Build(Nodes, Changes);
end;

/// <summary>AText mit Komma an AList anhängen.</summary>
function Joined(const AList, AText: string): string;
begin
  Result := AText;
  if AList <> '' then
  begin
    Result := AList + ',' + AText;
  end;
end;

function TOutlineBefore.Marks: string;
const
  cNames: array[TAtlasOutlineNodeChange] of string = ('', 'neu', 'geändert');
var
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
  mIndex: Integer;
begin
  Result := '';
  mNodes := Nodes;
  mSet := Build;
  Assert.AreEqual(Integer(Length(mNodes)), Integer(Length(mSet.Marks)), 'je Knoten eine Marke');
  for mIndex := 0 to High(mNodes) do
  begin
    if mSet.Marks[mIndex] <> TAtlasOutlineNodeChange.None then
    begin
      Result := Joined(Result, mNodes[mIndex].Name + ':' + cNames[mSet.Marks[mIndex]]);
    end;
  end;
end;

function TOutlineBefore.Own: string;
var
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
  mIndex: Integer;
begin
  Result := '';
  mNodes := Nodes;
  mSet := Build;
  Assert.AreEqual(Integer(Length(mNodes)), Integer(Length(mSet.Own)), 'je Knoten ein Eintrag');
  for mIndex := 0 to High(mNodes) do
  begin
    if mSet.Own[mIndex] then
    begin
      Result := Joined(Result, mNodes[mIndex].Name);
    end;
  end;
end;

function TOutlineBefore.Deleted: string;
var
  mNodes: TAtlasOutlineNodes;
  mSet: TAtlasOutlineChangeSet;
  mIndex: Integer;
begin
  Result := '';
  mNodes := Nodes;
  mSet := Build;
  Assert.AreEqual(Integer(Length(mNodes)), Integer(Length(mSet.Deleted)), 'je Knoten eine Zahl');
  for mIndex := 0 to High(mNodes) do
  begin
    if mSet.Deleted[mIndex] > 0 then
    begin
      Result := Joined(Result, mNodes[mIndex].Name + ':' + IntToStr(mSet.Deleted[mIndex]));
    end;
  end;
end;

{ TFakeOutlineChanges }

procedure TFakeOutlineChanges.Compare(const AFileName, AOld, ANew: string);
var
  mLines: TArray<string>;
begin
  mLines := TTextLines.SplitLines(ANew);
  FKnown := True;
  FFileName := AFileName;
  FLineCount := Length(mLines);
  FChanges := TAtlasLineChanges.Compute(TTextLines.SplitLines(AOld), mLines);
end;

procedure TFakeOutlineChanges.Forget;
begin
  FKnown := False;
end;

function TFakeOutlineChanges.Current: IAtlasLineChanges;
begin
  Result := Self;
end;

function TFakeOutlineChanges.Enabled: Boolean;
begin
  Result := True;
end;

procedure TFakeOutlineChanges.GoToChange(AForward: Boolean);
begin
  // Springt nicht.
end;

function TFakeOutlineChanges.Snapshot(const AFileName: string; out AChanges: TAtlasLineChangeList;
  out ALineCount: Integer): Boolean;
begin
  AChanges := nil;
  ALineCount := 0;
  Result := FKnown and SameText(AFileName, FFileName);
  if Result then
  begin
    AChanges := FChanges;
    ALineCount := FLineCount;
  end;
end;

function TFakeOutlineChanges.BlameAt(AWnd: THandle; AX, AY: Integer; out ACommit: TAtlasBlameCommit): Boolean;
begin
  ACommit := Default(TAtlasBlameCommit);
  Result := False;
end;

procedure TFakeOutlineChanges.RefreshBlameTip;
begin
  // Kein Hover.
end;

procedure TFakeOutlineChanges.HideBlameTip;
begin
  // Kein Hover.
end;

procedure TFakeOutlineChanges.BlameHooksChanged;
begin
  // Keine Zeilenhistorie.
end;

end.
