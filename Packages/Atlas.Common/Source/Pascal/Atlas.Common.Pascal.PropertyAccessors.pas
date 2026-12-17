/// <summary>Liest die Namen hinter read und write im Kopf einer Property.</summary>
/// <remarks>
/// Zugriffe im Kopf einer Property: die Namen hinter read und write (property Enabled: Boolean read GetEnabled
/// write SetEnabled;). Gemeinsam für Namensauflösung, Inline-Prüfung, Sichtbarkeitsregeln und die Reihenfolge der
/// Vervollständigung (Getter und Setter hinter ihre Property).</remarks>
unit Atlas.Common.Pascal.PropertyAccessors;

interface

type
  TPropertyAccessors = class
  public
    /// <summary>Wort hinter AKeyword (read, write) in ASignature; '' ohne.</summary>
    class function Accessor(const ASignature, AKeyword: string): string; static;
    /// <summary>Namen hinter read und write in dieser Reihenfolge; bei read FPunkt.X nur FPunkt.</summary>
    class function Names(const ASignature: string): TArray<string>; static;
  end;

implementation

uses
  System.SysUtils;

/// <summary>Wörter der Signatur; ";" trennt wie ein Leerzeichen.</summary>
function Words(const ASignature: string): TArray<string>;
begin
  Result := ASignature.Replace(';', ' ').Split([' '], TStringSplitOptions.ExcludeEmpty);
end;

class function TPropertyAccessors.Accessor(const ASignature, AKeyword: string): string;
var
  mWords: TArray<string>;
  mIndex: Integer;
begin
  Result := '';
  mWords := Words(ASignature);
  for mIndex := 0 to High(mWords) - 1 do
  begin
    if SameText(mWords[mIndex], AKeyword) then
    begin
      Exit(mWords[mIndex + 1]);
    end;
  end;
end;

class function TPropertyAccessors.Names(const ASignature: string): TArray<string>;
var
  mWords: TArray<string>;
  mIndex: Integer;
  mName: string;
begin
  Result := nil;
  mWords := Words(ASignature);
  for mIndex := 0 to High(mWords) - 1 do
  begin
    if SameText(mWords[mIndex], 'read') or SameText(mWords[mIndex], 'write') then
    begin
      mName := mWords[mIndex + 1];
      if Pos('.', mName) > 0 then
      begin
        mName := Copy(mName, 1, Pos('.', mName) - 1);
      end;
      Result := Result + [mName];
    end;
  end;
end;

end.
