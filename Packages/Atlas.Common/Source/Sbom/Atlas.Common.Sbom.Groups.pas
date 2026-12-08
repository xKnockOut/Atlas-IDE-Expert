unit Atlas.Common.Sbom.Groups;

// Bibliotheksgruppen der Delphi-Installation (#3613): Zu welcher Komponente der Stückliste gehört eine Unit oder
// ein Package der Installation (Delphi RTL, VCL, FMX, FireDAC, Indy …)? Entschieden wird am Namen, damit die
// Zuordnung auch ohne Installation gilt (CI unter Linux): erst der Namensraum (Vcl.Forms), dann die alten Namen
// ohne Namensraum (Forms, SysUtils) und Indy (IdHTTP).

interface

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
    cIndy = 'Indy';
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

/// <summary>Indy ohne Namensraum: Id gefolgt von einem Großbuchstaben (IdHTTP, IdGlobal).</summary>
function IsIndyName(const AName: string): Boolean;
begin
  Result := (Length(AName) > 2) and StartsStr('Id', AName) and CharInSet(AName[3], ['A'..'Z']) and
    (Pos('.', AName) = 0);
end;

{ TSbomGroups }

class function TSbomGroups.OfUnit(const AUnitName: string): string;
var
  mDot: Integer;
  mNamespace: string;
  mEntry: TNamespaceGroup;
begin
  Result := '';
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
  if IsIndyName(AUnitName) then
  begin
    Result := cIndy;
  end
  else if Listed(AUnitName, cLegacyRuntime) then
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
  else if Pos('\indy', mPath) > 0 then
  begin
    Result := cIndy;
  end
  else if Pos('\datasnap\', mPath) > 0 then
  begin
    Result := cDataSnap;
  end
  else if (Pos('\data\', mPath) > 0) or (Pos('\ibx\', mPath) > 0) then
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
begin
  Result := '';
  mName := LowerCase(ChangeFileExt(APackageName, ''));
  if (mName = 'rtl') or (mName = 'bindengine') or (mName = 'bindcomp') then
  begin
    Result := cRuntime;
  end
  else if StartsStr('vcl', mName) or StartsStr('bindcompvcl', mName) then
  begin
    Result := cVcl;
  end
  else if StartsStr('fmx', mName) or StartsStr('bindcompfmx', mName) then
  begin
    Result := cFmx;
  end
  else if StartsStr('firedac', mName) then
  begin
    Result := cFireDac;
  end
  else if StartsStr('indy', mName) then
  begin
    Result := cIndy;
  end
  else if (mName = 'dbrtl') or (mName = 'dbxcds') or (mName = 'adortl') or StartsStr('dbx', mName) then
  begin
    Result := cData;
  end
  else if StartsStr('dsnap', mName) or StartsStr('datasnap', mName) then
  begin
    Result := cDataSnap;
  end
  else if mName = 'xmlrtl' then
  begin
    Result := cXml;
  end
  else if mName = 'soaprtl' then
  begin
    Result := cSoap;
  end
  else if StartsStr('inet', mName) or StartsStr('websnap', mName) then
  begin
    Result := cWeb;
  end;
end;

end.
