unit Atlas.Common.Semantics.RenameDocs.Tests;

// Tests für Umbenennen mit XMLDoc (#2424): <param>/<paramref> an Deklaration und
// Rumpf, cref einfach und qualifiziert; freier Text,
// gleichnamige Parameter anderer Routinen und fremde Ziele bleiben, nicht
// auflösbare cref mit dem Namen erscheinen als nicht geänderte Stellen.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TRenameDocsTests = class
  public
    [Test]
    procedure ParameterRenamesParamAndParamRef;
    [Test]
    procedure ParameterKeepsOtherRoutinesAndText;
    [Test]
    procedure TypeRenamesCrefs;
    [Test]
    procedure MemberRenamesQualifiedAndUnqualifiedCref;
    [Test]
    procedure UnresolvedCrefIsUnchangedLocation;
    [Test]
    procedure RenamedDocIsConsistentAgain;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.StrUtils,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Common.Index.Contract,
  Atlas.Common.Index.SymbolIndex,
  Atlas.Common.Index.Extractor,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.Renames,
  Atlas.Common.Semantics.References,
  Atlas.Text.Lines;

const
  cProbeFile = 'C:\P\Probe.pas';

  cUnitProbe =
    'unit Probe;'#10 +                                                                          // 0
    'interface'#10 +                                                                            // 1
    'type'#10 +                                                                                 // 2
    '  TKundenQuelle = class'#10 +                                                              // 3
    '  public'#10 +                                                                             // 4
    '    /// <summary>Lädt den Kunden.</summary>'#10 +                                          // 5
    '    function Lade(ANummer: Integer): string; virtual;'#10 +                                // 6
    '    /// <summary>Vor <see cref="Lade"/> aufrufen.</summary>'#10 +                          // 7
    '    procedure Pruefe;'#10 +                                                                // 8
    '  end;'#10 +                                                                               // 9
    '  /// <summary>Wie <see cref="TKundenQuelle"/>, nicht <see cref="Fremd.TKundenQuelle"/>.</summary>'#10 + // 10
    '  TDbKundenQuelle = class(TKundenQuelle)'#10 +                                             // 11
    '  public'#10 +                                                                             // 12
    '    /// <summary>Speichert <paramref name="AName"/> unter ANummer, nicht AName.</summary>'#10 + // 13
    '    /// <param name="ANummer">Kundennummer.</param>'#10 +                                  // 14
    '    /// <param name="AName">Neuer Name.</param>'#10 +                                      // 15
    '    procedure Speichere(ANummer: Integer; const AName: string);'#10 +                      // 16
    '    /// <param name="AName">Anderer.</param>'#10 +                                         // 17
    '    procedure Merke(const AName: string);'#10 +                                            // 18
    '    /// <summary>Holt, siehe <see cref="T:TKundenQuelle.Lade"/>.</summary>'#10 +           // 19
    '    function Lade(ANummer: Integer): string; override;'#10 +                               // 20
    '  end;'#10 +                                                                               // 21
    '  /// <summary>Liste.</summary>'#10 +                                                      // 22
    '  /// <typeparam name="T">Element.</typeparam>'#10 +                                       // 23
    '  TListe<T> = class'#10 +                                                                  // 24
    '    /// <summary>Hängt <typeparamref name="T"/> an.</summary>'#10 +                        // 25
    '    procedure Add(const AItem: T);'#10 +                                                   // 26
    '  end;'#10 +                                                                               // 27
    'implementation'#10 +                                                                       // 28
    '/// <summary>Am Rumpf: <paramref name="AName"/>.</summary>'#10 +                           // 29
    'procedure TDbKundenQuelle.Speichere(ANummer: Integer; const AName: string);'#10 +          // 30
    'begin'#10 +                                                                                // 31
    '  Merke(AName);'#10 +                                                                      // 32
    'end;'#10 +                                                                                 // 33
    'procedure TDbKundenQuelle.Merke(const AName: string);'#10 +                                // 34
    'begin'#10 +                                                                                // 35
    'end;'#10 +                                                                                 // 36
    'function TKundenQuelle.Lade(ANummer: Integer): string;'#10 +                               // 37
    'begin'#10 +                                                                                // 38
    '  Result := '''';'#10 +                                                                    // 39
    'end;'#10 +                                                                                 // 40
    'procedure TKundenQuelle.Pruefe;'#10 +                                                      // 41
    'begin'#10 +                                                                                // 42
    'end;'#10 +                                                                                 // 43
    'function TDbKundenQuelle.Lade(ANummer: Integer): string;'#10 +                             // 44
    'begin'#10 +                                                                                // 45
    '  Result := '''';'#10 +                                                                    // 46
    'end;'#10 +                                                                                 // 47
    'procedure TListe<T>.Add(const AItem: T);'#10 +                                             // 48
    'begin'#10 +                                                                                // 49
    'end;'#10 +                                                                                 // 50
    'end.';

/// <summary>Stelle des ersten ganzen Worts AName in Zeile ALine (0-basiert) des Probetexts.</summary>
function SpotOf(ALine: Integer; const AName: string): TTextPosition;
var
  mText: string;
  mIndex: Integer;
begin
  mText := TTextLines.SplitLines(cUnitProbe)[ALine];
  mIndex := Pos(AName, mText);
  while (mIndex > 0) and (CharInSet(mText[mIndex + Length(AName)], ['A'..'Z', 'a'..'z', '0'..'9', '_']) or
    ((mIndex > 1) and CharInSet(mText[mIndex - 1], ['A'..'Z', 'a'..'z', '0'..'9', '_']))) do
  begin
    mIndex := Pos(AName, mText, mIndex + 1);
  end;
  Assert.IsTrue(mIndex > 0, Format('"%s" fehlt in Zeile %d', [AName, ALine]));
  Result := TTextPosition.Create(ALine, mIndex - 1);
end;

function ReadProbe(const AFileName: string; out AText: string): Boolean;
begin
  Result := SameText(AFileName, cProbeFile);
  if Result then
  begin
    AText := cUnitProbe;
  end;
end;

/// <summary>Umbenennen an APosition nach ANewName; AUnchanged erhält die nicht geänderten Stellen.</summary>
function RenameAt(const APosition: TTextPosition; const ANewName: string;
  out AUnchanged: TArray<TReferenceLocation>): TArray<TRenameEdit>;
var
  mIndex: ISymbolIndex;
  mResolver: TNameResolver;
  mTree: TSyntaxTree;
begin
  mIndex := TSymbolIndex.Create;
  mIndex.AddUnit(TIndexExtractor.ExtractText(cUnitProbe, cProbeFile, nil));
  mResolver := TNameResolver.Create(mIndex);
  mTree := TSyntaxTreeCache.Parse(cUnitProbe);
  try
    Result := TRenames.Edits(mResolver, mIndex, mTree, TReferenceSearch.Create(cProbeFile, APosition, True,
      [cProbeFile], ReadProbe), TRenameRequest.Create(ANewName), AUnchanged);
  finally
    mTree.Free;
    mResolver.Free;
  end;
end;

/// <summary>Probetext mit AEdits (alle in cProbeFile), von hinten angewendet.</summary>
function Applied(const AEdits: TArray<TRenameEdit>): string;
var
  mLines: TArray<string>;
  mOrdered: TStringList;
  mIndex, mEdit: Integer;
  mRange: TTextRange;
begin
  mLines := TTextLines.SplitLines(cUnitProbe);
  mOrdered := TStringList.Create;
  try
    for mIndex := 0 to High(AEdits) do
    begin
      Assert.AreEqual(cProbeFile, AEdits[mIndex].FileName);
      Assert.AreEqual(AEdits[mIndex].Range.StartPos.Line, AEdits[mIndex].Range.EndPos.Line, 'einzeilig');
      mOrdered.AddObject(Format('%.5d:%.5d', [AEdits[mIndex].Range.StartPos.Line,
        AEdits[mIndex].Range.StartPos.Character]), TObject(mIndex));
    end;
    mOrdered.Sort;
    for mIndex := mOrdered.Count - 1 downto 0 do
    begin
      mEdit := Integer(mOrdered.Objects[mIndex]);
      mRange := AEdits[mEdit].Range;
      mLines[mRange.StartPos.Line] := Copy(mLines[mRange.StartPos.Line], 1, mRange.StartPos.Character) +
        AEdits[mEdit].NewText + Copy(mLines[mRange.StartPos.Line], mRange.EndPos.Character + 1, MaxInt);
    end;
  finally
    mOrdered.Free;
  end;
  Result := string.Join(#10, mLines);
end;

function LineOf(const AText: string; ALine: Integer): string;
begin
  Result := TTextLines.SplitLines(AText)[ALine];
end;

{ TRenameDocsTests }

procedure TRenameDocsTests.ParameterRenamesParamAndParamRef;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  mText := Applied(RenameAt(SpotOf(30, 'AName'), 'ANeuerName', mUnchanged));
  Assert.AreEqual('    /// <summary>Speichert <paramref name="ANeuerName"/> unter ANummer, nicht AName.</summary>',
    LineOf(mText, 13));
  Assert.AreEqual('    /// <param name="ANeuerName">Neuer Name.</param>', LineOf(mText, 15));
  Assert.AreEqual('    procedure Speichere(ANummer: Integer; const ANeuerName: string);', LineOf(mText, 16));
  Assert.AreEqual('/// <summary>Am Rumpf: <paramref name="ANeuerName"/>.</summary>', LineOf(mText, 29));
  Assert.AreEqual('procedure TDbKundenQuelle.Speichere(ANummer: Integer; const ANeuerName: string);',
    LineOf(mText, 30));
  Assert.AreEqual('  Merke(ANeuerName);', LineOf(mText, 32));
  Assert.AreEqual(0, Integer(Length(mUnchanged)));
end;

procedure TRenameDocsTests.ParameterKeepsOtherRoutinesAndText;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  mText := Applied(RenameAt(SpotOf(16, 'AName'), 'ANeuerName', mUnchanged));
  Assert.AreEqual('    /// <param name="AName">Anderer.</param>', LineOf(mText, 17), 'andere Routine');
  Assert.IsTrue(EndsStr('nicht AName.</summary>', LineOf(mText, 13)), 'freier Text');
  Assert.AreEqual('    /// <param name="ANummer">Kundennummer.</param>', LineOf(mText, 14));
end;

procedure TRenameDocsTests.TypeRenamesCrefs;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  mText := Applied(RenameAt(SpotOf(3, 'TKundenQuelle'), 'TBasis', mUnchanged));
  Assert.AreEqual('  /// <summary>Wie <see cref="TBasis"/>, nicht <see cref="Fremd.TKundenQuelle"/>.</summary>',
    LineOf(mText, 10));
  Assert.AreEqual('    /// <summary>Holt, siehe <see cref="T:TBasis.Lade"/>.</summary>', LineOf(mText, 19));
  Assert.AreEqual('  TDbKundenQuelle = class(TBasis)', LineOf(mText, 11));
end;

procedure TRenameDocsTests.MemberRenamesQualifiedAndUnqualifiedCref;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  mText := Applied(RenameAt(SpotOf(6, 'Lade'), 'Hole', mUnchanged));
  Assert.AreEqual('    /// <summary>Vor <see cref="Hole"/> aufrufen.</summary>', LineOf(mText, 7));
  Assert.AreEqual('    /// <summary>Holt, siehe <see cref="T:TKundenQuelle.Hole"/>.</summary>', LineOf(mText, 19));
  Assert.AreEqual('function TKundenQuelle.Hole(ANummer: Integer): string;', LineOf(mText, 37));
end;

procedure TRenameDocsTests.UnresolvedCrefIsUnchangedLocation;
var
  mUnchanged: TArray<TReferenceLocation>;
  mLocation: TReferenceLocation;
  mFound: Boolean;
begin
  RenameAt(SpotOf(3, 'TKundenQuelle'), 'TBasis', mUnchanged);
  mFound := False;
  for mLocation in mUnchanged do
  begin
    if (mLocation.Range.StartPos.Line = 10) and (mLocation.Range.StartPos.Character =
      Pos('Fremd.TKundenQuelle', LineOf(cUnitProbe, 10)) + 5) then
    begin
      mFound := True;
      Assert.IsFalse(mLocation.Confidence.Renameable);
    end;
  end;
  Assert.IsTrue(mFound, 'cref Fremd.TKundenQuelle zum Prüfen');
end;

procedure TRenameDocsTests.RenamedDocIsConsistentAgain;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  // Jede param-Zeile nennt nach dem Umbenennen einen Parameter der Signatur darunter.
  mText := Applied(RenameAt(SpotOf(16, 'ANummer'), 'AId', mUnchanged));
  Assert.AreEqual('    /// <param name="AId">Kundennummer.</param>', LineOf(mText, 14));
  Assert.AreEqual('    procedure Speichere(AId: Integer; const AName: string);', LineOf(mText, 16));
  Assert.IsTrue(ContainsStr(LineOf(mText, 13), 'unter ANummer'), 'freier Text bleibt');
  Assert.AreEqual('    function Lade(ANummer: Integer): string; override;', LineOf(mText, 20));
end;

initialization
  TDUnitX.RegisterTestFixture(TRenameDocsTests);

end.
