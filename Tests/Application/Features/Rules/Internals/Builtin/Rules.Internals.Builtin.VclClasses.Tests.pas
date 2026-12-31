unit Rules.Internals.Builtin.VclClasses.Tests;

// Tests der Vorfahrenketten der VCL (#3390, #3401): Tabelle, Namen mit Unit, unbekannte Klassen, eigene Ableitungen
// aus der Datei und Aktionen, Menüpunkte und Grafiksteuerelemente.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TVclClassesTests = class
  public
    [Test]
    procedure ChainOfWindowControlComesFromTheTable;
    [Test]
    procedure ChainOfNonWindowComponents;
    [Test]
    procedure ChainOfQualifiedNameIsTheSame;
    [Test]
    procedure ChainOfUnknownClassIsEmpty;
    [Test]
    procedure ParentOfKnownAndUnknown;
    [Test]
    procedure HasIgnoresCase;
    [Test]
    procedure BareNameCutsTheUnit;
  end;

implementation

uses
  System.SysUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Semantics.Ancestry,
  Rules.Internals.Builtin.VclClasses;

/// <summary>Kette von AClassName ohne Index (nur die VCL-Tabelle), als Text mit Komma.</summary>
function ChainText(const AClassName: string): string;
var
  mAncestry: TAncestry;
begin
  mAncestry := TAncestry.Create(nil, Default(TUnitIndex));
  try
    Result := string.Join(',', TVclClasses.ChainOf(mAncestry, AClassName));
  finally
    mAncestry.Free;
  end;
end;

{ TVclClassesTests }

procedure TVclClassesTests.ChainOfWindowControlComesFromTheTable;
begin
  Assert.AreEqual('tlistbox,tcustomlistbox,tcustommultiselectlistcontrol,tcustomlistcontrol,twincontrol,tcontrol,' +
    'tcomponent', ChainText('TListBox'));
  Assert.AreEqual('tform,tcustomform,tscrollingwincontrol,twincontrol,tcontrol,tcomponent', ChainText('TForm'));
  Assert.AreEqual('tbutton,tcustombutton,tbuttoncontrol,twincontrol,tcontrol,tcomponent', ChainText('TButton'));
end;

procedure TVclClassesTests.ChainOfNonWindowComponents;
begin
  Assert.AreEqual('tmenuitem,tcomponent', ChainText('TMenuItem'));
  Assert.AreEqual('taction,tcustomaction,tcontainedaction,tbasicaction,tcomponent', ChainText('TAction'));
  Assert.AreEqual('ttoolbutton,tgraphiccontrol,tcontrol,tcomponent', ChainText('TToolButton'));
  Assert.AreEqual('ttimer,tcomponent', ChainText('TTimer'));
end;

procedure TVclClassesTests.ChainOfQualifiedNameIsTheSame;
begin
  Assert.AreEqual(ChainText('TListBox'), ChainText('Vcl.StdCtrls.TListBox'));
end;

procedure TVclClassesTests.ChainOfUnknownClassIsEmpty;
begin
  Assert.AreEqual('', ChainText('TMeinDing'));
  Assert.AreEqual('', ChainText(''));
  // TBitBtn ist bewusst nicht in der Tabelle: Seine Kette ist nicht sicher.
  Assert.AreEqual('', ChainText('TBitBtn'));
end;

procedure TVclClassesTests.ParentOfKnownAndUnknown;
begin
  Assert.AreEqual('TCustomAction', TVclClasses.ParentOf('TAction'));
  Assert.AreEqual('TCustomAction', TVclClasses.ParentOf('taction'));
  Assert.AreEqual('', TVclClasses.ParentOf('TMeinDing'));
end;

procedure TVclClassesTests.HasIgnoresCase;
begin
  Assert.IsTrue(TVclClasses.Has(TArray<string>.Create('tlistbox', 'twincontrol'), 'TWinControl'));
  Assert.IsFalse(TVclClasses.Has(TArray<string>.Create('tlistbox'), 'TWinControl'));
end;

procedure TVclClassesTests.BareNameCutsTheUnit;
begin
  Assert.AreEqual('TListBox', TVclClasses.BareName('Vcl.StdCtrls.TListBox'));
  Assert.AreEqual('TListBox', TVclClasses.BareName('TListBox'));
  Assert.AreEqual('', TVclClasses.BareName(''));
end;

initialization
  TDUnitX.RegisterTestFixture(TVclClassesTests);

end.
