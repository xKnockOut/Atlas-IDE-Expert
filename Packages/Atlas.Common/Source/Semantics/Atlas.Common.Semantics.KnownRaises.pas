/// <summary>Tabelle bekannter Exceptions von RTL-Routinen ohne XMLDoc.</summary>
/// <remarks>
/// Bekannte Exceptions von Routinen der RTL, deren Quelltext keine XMLDoc trägt (StrToInt löst EConvertError aus).
/// Eine Tabelle für alle: die Vervollständigung nach "on E: " (#483) und „Kann auslösen“ im Hover (#2598).
/// Gesucht wird nur über den Namen ohne Empfänger; wer eine eigene Routine gleichen Namens aufruft, fragt
/// nicht.</remarks>
unit Atlas.Common.Semantics.KnownRaises;

interface

type
  /// <summary>Bekannte Exception einer Routine der RTL ohne XMLDoc.</summary>
  TKnownRaise = record
    Routine: string;
    ClassName: string;
    UnitName: string;
  end;

  TKnownRaises = class
  public
    /// <summary>Bekannte Exceptions der RTL-Routine AName (ohne Unit, ohne Empfänger); nil ohne.</summary>
    class function Find(const AName: string): TArray<TKnownRaise>; static;
  end;

implementation

uses
  System.SysUtils;

const
  cSysUtils = 'System.SysUtils';
  cClasses = 'System.Classes';
  cTable: array[0..23] of TKnownRaise = (
    (Routine: 'StrToInt'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToInt64'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToUInt'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToUInt64'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToFloat'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToCurr'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToDate'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToTime'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToDateTime'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StrToBool'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'StringToGUID'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'EncodeDate'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'EncodeTime'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'EncodeDateTime'; ClassName: 'EConvertError'; UnitName: 'System.DateUtils'),
    (Routine: 'Format'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'FmtStr'; ClassName: 'EConvertError'; UnitName: cSysUtils),
    (Routine: 'Abort'; ClassName: 'EAbort'; UnitName: cSysUtils),
    (Routine: 'Assert'; ClassName: 'EAssertionFailed'; UnitName: cSysUtils),
    (Routine: 'RaiseLastOSError'; ClassName: 'EOSError'; UnitName: cSysUtils),
    (Routine: 'RaiseLastWin32Error'; ClassName: 'EOSError'; UnitName: cSysUtils),
    (Routine: 'OutOfMemoryError'; ClassName: 'EOutOfMemory'; UnitName: cSysUtils),
    (Routine: 'LoadFromFile'; ClassName: 'EFOpenError'; UnitName: cClasses),
    (Routine: 'SaveToFile'; ClassName: 'EFCreateError'; UnitName: cClasses),
    (Routine: 'ReadBuffer'; ClassName: 'EReadError'; UnitName: cClasses));

{ TKnownRaises }

class function TKnownRaises.Find(const AName: string): TArray<TKnownRaise>;
var
  mKnown: TKnownRaise;
begin
  Result := nil;
  for mKnown in cTable do
  begin
    if SameText(mKnown.Routine, AName) then
    begin
      Result := Result + [mKnown];
    end;
  end;
end;

end.
