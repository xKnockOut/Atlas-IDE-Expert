unit Atlas.IDE.Welcome.Core.HostLayout.TestSupport;

// Schlüssel WelcomePage der IDE für die Tests von Sicherung und Raster.

interface

uses
  Atlas.IDE.Welcome.Core.RegistryBackup,
  Atlas.IDE.Welcome.Core.HostLayout,
  Atlas.IDE.Welcome.Foundation.Registry;

const
  cWelcomePath = 'Software\Embarcadero\BDS\23.0\WelcomePage';

/// <summary>Zahlenwert AName für einen Schlüssel.</summary>
function Number(const AName: string; AValue: Integer): TAtlasRegValue;

/// <summary>Schlüssel WelcomePage wie im Export der Registry aus Delphi 12 (BDS 23.0).</summary>
function Delphi12Export: TAtlasRegKey;

/// <summary>Schlüssel WelcomePage nach „Atlas-Layout anwenden“ früherer Fassungen: „Atlas“ oben über zwei
/// Zeilen, die Bereiche der IDE darunter, „Neu in Atlas“ ausgeblendet.</summary>
function OldAtlasLayout: TAtlasRegKey;

/// <summary>Raster aus AKey; gibt AKey frei.</summary>
function ReadLayout(AKey: TAtlasRegKey): TAtlasHostLayout;

implementation

uses
  System.SysUtils,
  DUnitX.TestFramework;

function Number(const AName: string; AValue: Integer): TAtlasRegValue;
begin
  Result := TAtlasRegValue.Create(AName, TAtlasRegKind.Number, IntToStr(AValue));
end;

/// <summary>Kachel AId an APlace: Zeile, Spalte, Zeilen- und Spaltenspanne.</summary>
procedure AddItem(ALayout: TAtlasRegKey; AIndex: Integer; const AId: string; const APlace: array of Integer);
var
  mItem: TAtlasRegKey;
begin
  Assert.AreEqual(4, Integer(Length(APlace)), 'Zeile, Spalte, Zeilenspanne, Spaltenspanne');
  mItem := ALayout.AddKey('Item ' + IntToStr(AIndex));
  mItem.SetValue(TAtlasRegValue.Create('PluginID', TAtlasRegKind.Text, AId));
  mItem.SetValue(Number('Row', APlace[0]));
  mItem.SetValue(Number('Column', APlace[1]));
  mItem.SetValue(Number('RowSpan', APlace[2]));
  mItem.SetValue(Number('ColumnSpan', APlace[3]));
end;

function Delphi12Export: TAtlasRegKey;
var
  mLayout, mAvailable: TAtlasRegKey;
begin
  Result := TAtlasRegKey.Create('WelcomePage');
  Result.SetValue(TAtlasRegValue.Create('Background_Dark', TAtlasRegKind.Text,
    'C:\ProgramData\Embarcadero\BDS\23.0\Background images\Lights at the Night Circus.jpg'));
  Result.SetValue(TAtlasRegValue.Create('Background_Light', TAtlasRegKind.Text, ''));
  mAvailable := Result.AddKey('AvailablePlugins');
  mAvailable.SetValue(TAtlasRegValue.Create('0', TAtlasRegKind.Text, 'Embarcadero.WelcomePagePlugin.GetItPromoted'));
  mAvailable.SetValue(TAtlasRegValue.Create('1', TAtlasRegKind.Text, 'Embarcadero.WelcomePagePlugin.CreateNew'));
  mLayout := Result.AddKey('Layout');
  mLayout.SetValue(Number('RowsCount', 2));
  mLayout.SetValue(Number('ColumnsCount', 3));
  AddItem(mLayout, 0, 'Embarcadero.WelcomePagePlugin.GetItNewIn', [0, 0, 2, 1]);
  AddItem(mLayout, 1, 'Embarcadero.WelcomePagePlugin.OpenRecent', [0, 1, 2, 1]);
  AddItem(mLayout, 2, 'Embarcadero.WelcomePagePlugin.Learn', [0, 2, 2, 1]);
end;

function OldAtlasLayout: TAtlasRegKey;
var
  mLayout, mAvailable: TAtlasRegKey;
begin
  Result := TAtlasRegKey.Create('WelcomePage');
  Result.SetValue(TAtlasRegValue.Create('Background_Dark', TAtlasRegKind.Text, 'Nacht.jpg'));
  mAvailable := Result.AddKey('AvailablePlugins');
  mAvailable.SetValue(TAtlasRegValue.Create('0', TAtlasRegKind.Text, 'Embarcadero.WelcomePagePlugin.GetItPromoted'));
  mAvailable.SetValue(TAtlasRegValue.Create('1', TAtlasRegKind.Text, 'Atlas.Welcome.news'));
  mAvailable.SetValue(TAtlasRegValue.Create('2', TAtlasRegKind.Text, 'Embarcadero.WelcomePagePlugin.CreateNew'));
  mLayout := Result.AddKey('Layout');
  mLayout.SetValue(Number('RowsCount', 4));
  mLayout.SetValue(Number('ColumnsCount', 3));
  AddItem(mLayout, 0, 'Atlas.Welcome.board', [0, 0, 2, 3]);
  AddItem(mLayout, 1, 'Embarcadero.WelcomePagePlugin.GetItNewIn', [2, 0, 2, 1]);
  AddItem(mLayout, 2, 'Embarcadero.WelcomePagePlugin.OpenRecent', [2, 1, 2, 1]);
  AddItem(mLayout, 3, 'Embarcadero.WelcomePagePlugin.Learn', [2, 2, 2, 1]);
end;

function ReadLayout(AKey: TAtlasRegKey): TAtlasHostLayout;
begin
  try
    Assert.IsTrue(TAtlasHostLayout.Read(AKey, Result), 'Raster lesbar');
  finally
    AKey.Free;
  end;
end;

end.
