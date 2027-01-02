/// <summary>Ordnet Units und Packages der Delphi-Installation nach ihrem Namen einer Bibliotheksgruppe der Stückliste
/// zu (#3613).</summary>
/// <remarks>
/// Bibliotheksgruppen der Delphi-Installation (#3613): Zu welcher Komponente der Stückliste gehört eine Unit oder
/// ein Package der Installation (Delphi RTL, VCL, FMX, FireDAC, Indy …)? Entschieden wird am Namen, damit die
/// Zuordnung auch ohne Installation gilt (CI unter Linux): erst der Namensraum (Vcl.Forms), dann die alten Namen
/// ohne Namensraum (Forms, SysUtils). Mitgelieferte Fremdbibliotheken (DUnitX, Indy, Skia4Delphi, Box2D, DUnit)
/// bilden eigene Gruppen; ihre Tabelle steht in Atlas.Common.Sbom.Internals.Bundled (#3894).</remarks>
unit Atlas.Common.Sbom.Internals.Groups;

interface

uses
  Atlas.Common.Sbom.Internals.Bundled;

type
  TSbomGroups = class
  public const
    cRuntime = 'Delphi RTL';
    cVcl = 'Delphi VCL';
    cFmx = 'Delphi FMX';
    cFireDac = 'Delphi FireDAC';
    cData = 'Delphi Data';
    cDataSnap = 'Delphi DataSnap';
    cXml = 'Delphi XML';
    cSoap = 'Delphi SOAP';
    cRest = 'Delphi REST';
    cWeb = 'Delphi Web';
    cIbx = 'Delphi IBX';
    cBde = 'Delphi BDE';
    cIndy = TSbomBundled.cIndy;
  public
    /// <summary>Gruppe der Unit AUnitName; '' bei Namen, die nicht zur Installation gehören.</summary>
    class function OfUnit(const AUnitName: string): string; static;
    /// <summary>Gruppe nach dem Pfad unter $(BDS) (source\rtl\common\System.Classes.pas); RTL, wenn der Pfad keine
    /// andere Gruppe nennt.</summary>
    class function OfInstallPath(const AInstallPath: string): string; static;
    /// <summary>Gruppe des Laufzeit-Packages APackageName (rtl, vcl, FireDACCommon …); '' bei fremden Packages.
    /// </summary>
    class function OfPackage(const APackageName: string): string; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils;

type
  TNamespaceGroup = record
    Namespace: string;
    Group: string;
  end;

const
  cNamespaces: array[0..16] of TNamespaceGroup = (
    (Namespace: 'System'; Group: TSbomGroups.cRuntime),
    (Namespace: 'Winapi'; Group: TSbomGroups.cRuntime),
    (Namespace: 'Posix'; Group: TSbomGroups.cRuntime),
    (Namespace: 'Macapi'; Group: TSbomGroups.cRuntime),
    (Namespace: 'Androidapi'; Group: TSbomGroups.cRuntime),
    (Namespace: 'iOSapi'; Group: TSbomGroups.cRuntime),
    (Namespace: 'Vcl'; Group: TSbomGroups.cVcl),
    (Namespace: 'FMX'; Group: TSbomGroups.cFmx),
    (Namespace: 'FireDAC'; Group: TSbomGroups.cFireDac),
    (Namespace: 'Data'; Group: TSbomGroups.cData),
    (Namespace: 'Datasnap'; Group: TSbomGroups.cDataSnap),
    (Namespace: 'Xml'; Group: TSbomGroups.cXml),
    (Namespace: 'Soap'; Group: TSbomGroups.cSoap),
    (Namespace: 'REST'; Group: TSbomGroups.cRest),
    (Namespace: 'Web'; Group: TSbomGroups.cWeb),
    (Namespace: 'IBX'; Group: TSbomGroups.cIbx),
    (Namespace: 'Bde'; Group: TSbomGroups.cBde));

  // Laufzeit-Packages der Installation: erst die ganzen Namen, dann die Vorsilben (Namespace = Name bzw. Vorsilbe,
  // klein geschrieben).
  cPackageNames: array[0..12] of TNamespaceGroup = (
    (Namespace: 'rtl'; Group: TSbomGroups.cRuntime),
    (Namespace: 'bindengine'; Group: TSbomGroups.cRuntime),
    (Namespace: 'bindcomp'; Group: TSbomGroups.cRuntime),
    (Namespace: 'dbrtl'; Group: TSbomGroups.cData),
    (Namespace: 'dbxcds'; Group: TSbomGroups.cData),
    (Namespace: 'adortl'; Group: TSbomGroups.cData),
    (Namespace: 'xmlrtl'; Group: TSbomGroups.cXml),
    (Namespace: 'soaprtl'; Group: TSbomGroups.cSoap),
    (Namespace: 'ibxpress'; Group: TSbomGroups.cIbx),
    (Namespace: 'ibxbindings'; Group: TSbomGroups.cIbx),
    (Namespace: 'restcomponents'; Group: TSbomGroups.cRest),
    (Namespace: 'restbackendcomponents'; Group: TSbomGroups.cRest),
    (Namespace: 'bdertl'; Group: TSbomGroups.cBde));

  cPackagePrefixes: array[0..10] of TNamespaceGroup = (
    (Namespace: 'vcl'; Group: TSbomGroups.cVcl),
    (Namespace: 'bindcompvcl'; Group: TSbomGroups.cVcl),
    (Namespace: 'fmx'; Group: TSbomGroups.cFmx),
    (Namespace: 'bindcompfmx'; Group: TSbomGroups.cFmx),
    (Namespace: 'firedac'; Group: TSbomGroups.cFireDac),
    (Namespace: 'indy'; Group: TSbomGroups.cIndy),
    (Namespace: 'dbx'; Group: TSbomGroups.cData),
    (Namespace: 'dsnap'; Group: TSbomGroups.cDataSnap),
    (Namespace: 'datasnap'; Group: TSbomGroups.cDataSnap),
    (Namespace: 'inet'; Group: TSbomGroups.cWeb),
    (Namespace: 'websnap'; Group: TSbomGroups.cWeb));

  // Units ohne Namensraum aus der RTL und der VCL (Namen vor Delphi XE2).
  cLegacyRuntime: array[0..36] of string = ('System', 'SysInit', 'SysUtils', 'Classes', 'Types', 'Variants',
    'VarUtils', 'Math', 'StrUtils', 'TypInfo', 'Windows', 'Messages', 'SysConst', 'DateUtils', 'IniFiles',
    'Registry', 'SyncObjs', 'ComObj', 'ActiveX', 'ShellAPI', 'ShlObj', 'CommCtrl', 'UxTheme', 'MMSystem',
    'Character', 'RTLConsts', 'Masks', 'IOUtils', 'Rtti', 'ZLib', 'Contnrs', 'WideStrUtils', 'ComConst',
    'ObjAuto', 'StdConvs', 'ConvUtils', 'AnsiStrings');

  cLegacyVcl: array[0..26] of string = ('Forms', 'Controls', 'Graphics', 'Dialogs', 'StdCtrls', 'ExtCtrls',
    'ComCtrls', 'Menus', 'Buttons', 'Grids', 'ImgList', 'ActnList', 'Mask', 'CheckLst', 'ToolWin', 'Clipbrd',
    'Printers', 'FileCtrl', 'ExtDlgs', 'Themes', 'Consts', 'ActnMan', 'ActnCtrls', 'Tabs', 'ValEdit',
    'Imaging', 'AppEvnts');

  cLegacyData: array[0..4] of string = ('DB', 'DBCtrls', 'DBGrids', 'DBClient', 'Provider');

function Listed(const AName: string; const AList: array of string): Boolean;
var
  mItem: string;
begin
  Result := False;
  for mItem in AList do
  begin
    if SameText(mItem, AName) then
    begin
      Exit(True);
    end;
  end;
end;

{ TSbomGroups }

class function TSbomGroups.OfUnit(const AUnitName: string): string;
var
  mDot: Integer;
  mNamespace: string;
  mEntry: TNamespaceGroup;
begin
  Result := TSbomBundled.OfUnit(AUnitName);
  if Result <> '' then
  begin
    Exit;
  end;
  mDot := Pos('.', AUnitName);
  if mDot > 1 then
  begin
    mNamespace := Copy(AUnitName, 1, mDot - 1);
    for mEntry in cNamespaces do
    begin
      if SameText(mEntry.Namespace, mNamespace) then
      begin
        Exit(mEntry.Group);
      end;
    end;
    Exit;
  end;
  if Listed(AUnitName, cLegacyRuntime) then
  begin
    Result := cRuntime;
  end
  else if Listed(AUnitName, cLegacyVcl) then
  begin
    Result := cVcl;
  end
  else if Listed(AUnitName, cLegacyData) then
  begin
    Result := cData;
  end;
end;

class function TSbomGroups.OfInstallPath(const AInstallPath: string): string;
var
  mPath: string;
begin
  mPath := '\' + LowerCase(AInstallPath.Replace('/', '\'));
  Result := TSbomBundled.OfInstallPath(AInstallPath);
  if Result <> '' then
  begin
    Exit;
  end;
  Result := cRuntime;
  if Pos('\vcl\', mPath) > 0 then
  begin
    Result := cVcl;
  end
  else if Pos('\fmx\', mPath) > 0 then
  begin
    Result := cFmx;
  end
  else if Pos('\firedac\', mPath) > 0 then
  begin
    Result := cFireDac;
  end
  else if Pos('\datasnap\', mPath) > 0 then
  begin
    Result := cDataSnap;
  end
  else if Pos('\ibx\', mPath) > 0 then
  begin
    Result := cIbx;
  end
  else if Pos('\rest\', mPath) > 0 then
  begin
    Result := cRest;
  end
  else if Pos('\bde\', mPath) > 0 then
  begin
    Result := cBde;
  end
  else if Pos('\data\', mPath) > 0 then
  begin
    Result := cData;
  end
  else if Pos('\soap\', mPath) > 0 then
  begin
    Result := cSoap;
  end
  else if Pos('\xml\', mPath) > 0 then
  begin
    Result := cXml;
  end
  else if (Pos('\internet\', mPath) > 0) or (Pos('\web\', mPath) > 0) then
  begin
    Result := cWeb;
  end;
end;

class function TSbomGroups.OfPackage(const APackageName: string): string;
var
  mName: string;
  mEntry: TNamespaceGroup;
begin
  Result := '';
  mName := LowerCase(ChangeFileExt(APackageName, ''));
  for mEntry in cPackageNames do
  begin
    if mName = mEntry.Namespace then
    begin
      Exit(mEntry.Group);
    end;
  end;
  for mEntry in cPackagePrefixes do
  begin
    if StartsStr(mEntry.Namespace, mName) then
    begin
      Exit(mEntry.Group);
    end;
  end;
end;

end.
