unit Atlas.Tests.RaisedSamples;

// Festes Ergebnis von „Kann auslösen“ (#2598) für die Tests der Daten und ihrer Darstellung im Hover.

interface

uses
  Atlas.Common.Semantics.RaisedExceptions;

type
  TRaisedSamples = class
  public
    /// <summary>Eine Ausnahme mit Weg und Fundstelle.</summary>
    class function Item(const AClassName: string; AOrigin: TRaiseOrigin; const APath: TArray<string>;
      const AFileName: string; ALine: Integer): TRaisedException; static;
    /// <summary>Ergebnis zu Load: zwei Ausnahmen bis Tiefe 3 und zwei virtuelle Aufrufe.</summary>
    class function Load: TRaisedExceptions; static;
  end;

implementation

class function TRaisedSamples.Item(const AClassName: string; AOrigin: TRaiseOrigin; const APath: TArray<string>;
  const AFileName: string; ALine: Integer): TRaisedException;
begin
  Result := Default(TRaisedException);
  Result.ClassName := AClassName;
  Result.Origin := AOrigin;
  Result.Path := APath;
  Result.FileName := AFileName;
  Result.Line := ALine;
end;

class function TRaisedSamples.Load: TRaisedExceptions;
begin
  Result := Default(TRaisedExceptions);
  Result.Target := 'Load';
  Result.Depth := 3;
  Result.Items := [Item('EFOpenError', TRaiseOrigin.Library_, TArray<string>.Create('ReadText',
    'TFileStream.Create'), 'C:\P\Config.pas', 20), Item('EAtlasConfig', TRaiseOrigin.Statement, nil,
    'C:\P\Parser.pas', 411)];
  Result.Virtuals := 2;
end;

end.
