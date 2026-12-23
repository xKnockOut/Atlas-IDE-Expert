/// <summary>Sperre für Umbauten an Dateien mit ungelösten Merge-Konflikten.</summary>
unit Atlas.Common.Documents.ConflictGuard.Tests;

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Tests von TConflictGuard.</summary>
  [TestFixture]
  TConflictGuardTests = class
  public
    /// <summary>Blöcke und einzelne Marken sperren mit Grund, Text ohne Marken nicht.</summary>
    [Test]
    procedure BlocksTextWithMarkers;
    /// <summary>Der Grund nennt jede Datei mit Marken; nicht lesbare und saubere zählen nicht.</summary>
    [Test]
    procedure BlocksAnyNamesEveryFile;
    /// <summary>Änderungen im Block und über ihn hinweg berühren ihn, andere nicht.</summary>
    [Test]
    procedure TouchesOnlyEditsAtTheBlock;
    /// <summary>Eine einzelne Marke ohne vollständigen Block zählt als Zeile.</summary>
    [Test]
    procedure StrayMarkerCountsAsLine;
  end;

implementation

uses
  Atlas.Common.Localization.Texts,
  Atlas.Common.Documents.Contract,
  Atlas.Common.Documents.ConflictGuard;

const
  /// <summary>Block in den Zeilen 2 bis 6 (ab 0).</summary>
  cConflict = 'unit A;'#10'interface'#10'<<<<<<< HEAD'#10'X := 1;'#10'======='#10'X := 2;'#10'>>>>>>> feature/x'#10 +
    'implementation'#10'end.'#10;
  /// <summary>Anfang eines Blocks ohne Trenner und Ende.</summary>
  cStray = 'unit A;'#10'<<<<<<< HEAD'#10'end.'#10;

/// <summary>Änderung, die die Zeilen AFrom bis vor ATo löscht.</summary>
function Lines(AFrom, ATo: Integer): TArray<TTextEdit>;
begin
  Result := [TTextEdit.Create(TTextRange.Create(AFrom, 0, ATo, 0), '')];
end;

{ TConflictGuardTests }

procedure TConflictGuardTests.BlocksTextWithMarkers;
var
  mLanguage: TTextLanguage;
  mReason: string;
begin
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.German);
    Assert.IsTrue(TConflictGuard.Blocks(cConflict, mReason), 'Block');
    Assert.AreEqual('Nichts geändert: Die Datei enthält noch ungelöste Merge-Konflikte', mReason);
    Assert.IsTrue(TConflictGuard.Blocks(cStray, mReason), 'Einzelne Marke');
    Assert.IsFalse(TConflictGuard.Blocks('unit A;'#10'end.', mReason), 'Ohne Marken');
    Assert.AreEqual('', mReason);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TConflictGuardTests.BlocksAnyNamesEveryFile;
var
  mLanguage: TTextLanguage;
  mReason: string;
  mRead: TDocumentReadText;
begin
  mRead :=
    function(const AFileName: string; out AText: string): Boolean
    begin
      AText := '';
      Result := AFileName <> 'Neu.pas';
      if (AFileName = 'A.pas') or (AFileName = 'C.pas') then
      begin
        AText := cConflict;
      end;
    end;
  mLanguage := TAtlasLocale.Language;
  try
    TAtlasLocale.Use(TTextLanguage.German);
    Assert.IsTrue(TConflictGuard.BlocksAny(['A.pas', 'B.pas', 'Neu.pas', 'C.pas'], mRead, mReason));
    Assert.AreEqual('Nichts geändert: Noch ungelöste Merge-Konflikte in A.pas, C.pas', mReason);
    Assert.IsFalse(TConflictGuard.BlocksAny(['B.pas', 'Neu.pas'], mRead, mReason));
    Assert.AreEqual('', mReason);
  finally
    TAtlasLocale.Use(mLanguage);
  end;
end;

procedure TConflictGuardTests.TouchesOnlyEditsAtTheBlock;
var
  mReason: string;
begin
  Assert.IsTrue(TConflictGuard.Touches(cConflict, Lines(3, 4), mReason), 'Eigene Fassung');
  Assert.AreNotEqual('', mReason);
  Assert.IsTrue(TConflictGuard.Touches(cConflict, Lines(5, 6), mReason), 'Andere Fassung');
  Assert.IsTrue(TConflictGuard.Touches(cConflict, Lines(1, 8), mReason), 'Über den Block hinweg');
  Assert.IsFalse(TConflictGuard.Touches(cConflict, Lines(0, 1), mReason), 'Davor');
  Assert.IsFalse(TConflictGuard.Touches(cConflict, Lines(7, 8), mReason), 'Dahinter');
  Assert.AreEqual('', mReason);
  Assert.IsFalse(TConflictGuard.Touches(cConflict, nil, mReason), 'Ohne Änderung');
end;

procedure TConflictGuardTests.StrayMarkerCountsAsLine;
var
  mReason: string;
begin
  Assert.AreEqual(1, Integer(Length(TConflictGuard.Areas(cStray))));
  Assert.IsTrue(TConflictGuard.Touches(cStray, Lines(1, 2), mReason), 'Marke');
  Assert.IsFalse(TConflictGuard.Touches(cStray, [TTextEdit.Create(TTextRange.Create(2, 0, 2, 3), '')], mReason), 'end');
end;

initialization
  TDUnitX.RegisterTestFixture(TConflictGuardTests);

end.
