unit Atlas.IDE.Base.ActivityBar.Hosting.Menu.Tests;

// Aktivitätsleisten (#3055), Kontextmenü: Einträge mit Zustand, Untermenüs, Trennstrich; ein Klick reicht die
// Aktion des Eintrags weiter, Start leert für den nächsten Aufruf.

interface

uses
  DUnitX.TestFramework;

type
  [TestFixture]
  TAtlasActivityMenuTests = class
  public
    [Test]
    procedure ClickRunsItsAction;
    [Test]
    procedure StartClears;
  end;

implementation

uses
  System.SysUtils,
  Vcl.Menus,
  Atlas.IDE.Base.ActivityBar.Hosting.Menu;

type
  /// <summary>Zählt die weitergereichten Aktionen.</summary>
  TMenuProbe = class
  public
    FRuns: Integer;
    FLast: string;
  end;

function NewMenu(const AProbe: TMenuProbe): TAtlasActivityMenu;
begin
  Result := TAtlasActivityMenu.Create(
    procedure(AAction: TProc)
    begin
      Inc(AProbe.FRuns);
      AAction();
    end);
end;

function Mark(const AProbe: TMenuProbe; const AText: string): TProc;
var
  mText: string;
begin
  mText := AText;
  Result :=
    procedure
    begin
      AProbe.FLast := mText;
    end;
end;

{ TAtlasActivityMenuTests }

procedure TAtlasActivityMenuTests.ClickRunsItsAction;
var
  mProbe: TMenuProbe;
  mMenu: TAtlasActivityMenu;
  mSub: TMenuItem;
begin
  mProbe := TMenuProbe.Create;
  mMenu := NewMenu(mProbe);
  try
    mMenu.Add(nil, 'Eins', Mark(mProbe, 'eins'));
    mMenu.AddState(nil, 'Zwei', Mark(mProbe, 'zwei'), False, True);
    mMenu.AddLine;
    mSub := mMenu.AddSub('Mehr');
    mMenu.Add(mSub, 'Drei', Mark(mProbe, 'drei'));
    Assert.AreEqual(4, Integer(mMenu.Menu.Items.Count));
    Assert.IsFalse(mMenu.Menu.Items[1].Enabled, 'gesperrt');
    Assert.IsTrue(mMenu.Menu.Items[1].Checked, 'Häkchen');
    Assert.AreEqual(1, Integer(mSub.Count));
    mMenu.Menu.Items[0].Click;
    Assert.AreEqual('eins', mProbe.FLast);
    mSub.Items[0].Click;
    Assert.AreEqual('drei', mProbe.FLast);
    Assert.AreEqual(2, mProbe.FRuns);
    mMenu.Menu.Items[2].Click;
    Assert.AreEqual(2, mProbe.FRuns, 'Trennstrich ohne Aktion');
  finally
    mMenu.Free;
    mProbe.Free;
  end;
end;

procedure TAtlasActivityMenuTests.StartClears;
var
  mProbe: TMenuProbe;
  mMenu: TAtlasActivityMenu;
begin
  mProbe := TMenuProbe.Create;
  mMenu := NewMenu(mProbe);
  try
    mMenu.Add(nil, 'Eins', Mark(mProbe, 'eins'));
    mMenu.Start;
    Assert.AreEqual(0, Integer(mMenu.Menu.Items.Count));
    mMenu.Add(nil, 'Zwei', Mark(mProbe, 'zwei'));
    mMenu.Menu.Items[0].Click;
    Assert.AreEqual('zwei', mProbe.FLast, 'neue Zählung ab 0');
  finally
    mMenu.Free;
    mProbe.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TAtlasActivityMenuTests);

end.
