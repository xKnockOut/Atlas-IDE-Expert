unit Atlas.Common.Semantics.RenameDocs.Tests;

// Tests für Umbenennen mit XMLDoc (#2424): <param>/<paramref> an Deklaration und
// Rumpf, <typeparam>/<typeparamref> von Typ und Methode, cref einfach und
// qualifiziert; freier Text,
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
    [Test]
    procedure TypeParameterRenamesTypeParamAndRef;
    [Test]
    procedure MethodTypeParameterRenamesOwnBlockOnly;
  end;

implementation

uses
  Atlas.Tests.SourceText,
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
    '    /// <summary>Hängt <typeparamref name="T"/> an, T bleibt.</summary>'#10 +              // 25
    '    procedure Add(const AItem: T);'#10 +                                                   // 26
    '    /// <typeparam name="U">Wert.</typeparam>'#10 +                                        // 27
    '    function Suche<U>(const AWert: U): Boolean;'#10 +                                      // 28
    '    /// <typeparam name="U">Anderer.</typeparam>'#10 +                                     // 29
    '    function Finde<U>(const AWert: U): Boolean;'#10 +                                      // 30
    '  end;'#10 +                                                                               // 31
    'implementation'#10 +                                                                       // 32
    '/// <summary>Am Rumpf: <paramref name="AName"/>.</summary>'#10 +                           // 33
    'procedure TDbKundenQuelle.Speichere(ANummer: Integer; const AName: string);'#10 +          // 34
    'begin'#10 +                                                                                // 35
    '  Merke(AName);'#10 +                                                                      // 36
    'end;'#10 +                                                                                 // 37
    'procedure TDbKundenQuelle.Merke(const AName: string);'#10 +                                // 38
    'begin'#10 +                                                                                // 39
    'end;'#10 +                                                                                 // 40
    'function TKundenQuelle.Lade(ANummer: Integer): string;'#10 +                               // 41
    'begin'#10 +                                                                                // 42
    '  Result := '''';'#10 +                                                                    // 43
    'end;'#10 +                                                                                 // 44
    'procedure TKundenQuelle.Pruefe;'#10 +                                                      // 45
    'begin'#10 +                                                                                // 46
    'end;'#10 +                                                                                 // 47
    'function TDbKundenQuelle.Lade(ANummer: Integer): string;'#10 +                             // 48
    'begin'#10 +                                                                                // 49
    '  Result := '''';'#10 +                                                                    // 50
    'end;'#10 +                                                                                 // 51
    'procedure TListe<T>.Add(const AItem: T);'#10 +                                             // 52
    'begin'#10 +                                                                                // 53
    'end;'#10 +                                                                                 // 54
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
      [cProbeFile], TTestSource.Reader(cProbeFile, cUnitProbe)), TRenameRequest.Create(ANewName), AUnchanged);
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
  mText := Applied(RenameAt(SpotOf(34, 'AName'), 'ANeuerName', mUnchanged));
  Assert.AreEqual('    /// <summary>Speichert <paramref name="ANeuerName"/> unter ANummer, nicht AName.</summary>',
    LineOf(mText, 13));
  Assert.AreEqual('    /// <param name="ANeuerName">Neuer Name.</param>', LineOf(mText, 15));
  Assert.AreEqual('    procedure Speichere(ANummer: Integer; const ANeuerName: string);', LineOf(mText, 16));
  Assert.AreEqual('/// <summary>Am Rumpf: <paramref name="ANeuerName"/>.</summary>', LineOf(mText, 33));
  Assert.AreEqual('procedure TDbKundenQuelle.Speichere(ANummer: Integer; const ANeuerName: string);',
    LineOf(mText, 34));
  Assert.AreEqual('  Merke(ANeuerName);', LineOf(mText, 36));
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
  Assert.AreEqual('function TKundenQuelle.Hole(ANummer: Integer): string;', LineOf(mText, 41));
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

procedure TRenameDocsTests.TypeParameterRenamesTypeParamAndRef;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  mText := Applied(RenameAt(SpotOf(24, 'T'), 'TElement', mUnchanged));
  Assert.AreEqual('  /// <typeparam name="TElement">Element.</typeparam>', LineOf(mText, 23));
  Assert.AreEqual('  TListe<TElement> = class', LineOf(mText, 24));
  Assert.AreEqual('    /// <summary>Hängt <typeparamref name="TElement"/> an, T bleibt.</summary>', LineOf(mText, 25));
  Assert.AreEqual('    procedure Add(const AItem: TElement);', LineOf(mText, 26));
end;

procedure TRenameDocsTests.MethodTypeParameterRenamesOwnBlockOnly;
var
  mUnchanged: TArray<TReferenceLocation>;
  mText: string;
begin
  mText := Applied(RenameAt(SpotOf(28, 'U'), 'TWert', mUnchanged));
  Assert.AreEqual('    /// <typeparam name="TWert">Wert.</typeparam>', LineOf(mText, 27));
  Assert.AreEqual('    function Suche<TWert>(const AWert: TWert): Boolean;', LineOf(mText, 28));
  Assert.AreEqual('    /// <typeparam name="U">Anderer.</typeparam>', LineOf(mText, 29), 'andere Methode');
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
