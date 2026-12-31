/// <summary>Schattentext eines Blocks (#1890), der Stück für Stück geschrieben wird.</summary>
/// <remarks>
/// - Der Editor zeichnet nur eine Zeile: Der Schattentext ist der Block in einer Zeile („try … finally X.Free;
///   end;“), die leere Zeile des Rumpfs als „…“.
/// - Tab schreibt den Rest des Blocks, Strg+→ das nächste Wort. Ist alles geschrieben, steht die Schreibmarke dort, wo
///   der Anbieter sie will.</remarks>
unit Atlas.IDE.Editor.Typing.Internals.GhostText;

interface

uses
  Atlas.IDE.Editor.Typing.Contract.Ghost;

type
  /// <summary>Text eines Blocks und wie viel davon schon im Puffer steht.</summary>
  TAtlasGhostText = class(TInterfacedObject, IAtlasGhostText)
  private
    FText: string;
    FDone: Integer;
  public
    /// <summary>AText: ganzer Block; AWritten: so viele Zeichen stehen schon im Puffer (die Einrückung der
    /// leeren Zeile).</summary>
    constructor Create(const AText: string; AWritten: Integer);
    /// <inheritdoc/>
    function Rest: string;
    /// <inheritdoc/>
    function Display: string;
    /// <inheritdoc/>
    function NextWord: string;
    /// <inheritdoc/>
    procedure Advance(const AText: string);
    /// <inheritdoc/>
    function Finished: Boolean;
    /// <summary>Wie viel von ABlock steht schon in der leeren Zeile ACurrent? Ihr Leerraum, wenn der Block damit
    /// beginnt, sonst 0 (dann ersetzt das erste Schreiben ACurrent).</summary>
    class function Written(const ABlock, ACurrent: string): Integer; static;
  end;

implementation

uses
  System.SysUtils,
  System.Math,
  Atlas.Text.Chars;

{ TAtlasGhostText }

constructor TAtlasGhostText.Create(const AText: string; AWritten: Integer);
begin
  inherited Create;
  FText := AText;
  FDone := EnsureRange(AWritten, 0, Length(AText));
end;

function TAtlasGhostText.Rest: string;
begin
  Result := Copy(FText, FDone + 1, MaxInt);
end;

function TAtlasGhostText.Display: string;
var
  mLine: string;
  mParts: TArray<string>;
begin
  mParts := nil;
  for mLine in Rest.Split([#13#10, #10]) do
  begin
    if Trim(mLine) = '' then
    begin
      mParts := mParts + ['…'];
    end
    else
    begin
      mParts := mParts + [Trim(mLine)];
    end;
  end;
  // Ein Rest, der mit dem Zeilenumbruch beginnt, zeigt nicht erst ein „…“ für die schon geschriebene Zeile.
  if (Length(mParts) > 1) and (mParts[0] = '…') and (Rest <> '') and CharInSet(Rest[1], [#13, #10]) then
  begin
    Delete(mParts, 0, 1);
  end;
  Result := string.Join(' ', mParts);
end;

function TAtlasGhostText.NextWord: string;
var
  mIndex: Integer;
begin
  mIndex := FDone + 1;
  while (mIndex <= Length(FText)) and CharInSet(FText[mIndex], [' ', #9, #13, #10]) do
  begin
    Inc(mIndex);
  end;
  if (mIndex <= Length(FText)) and TTextChars.IsIdentChar(FText[mIndex]) then
  begin
    while (mIndex <= Length(FText)) and TTextChars.IsIdentChar(FText[mIndex]) do
    begin
      Inc(mIndex);
    end;
  end
  else
  begin
    while (mIndex <= Length(FText)) and not TTextChars.IsIdentChar(FText[mIndex]) and
      not CharInSet(FText[mIndex], [' ', #9, #13, #10]) do
    begin
      Inc(mIndex);
    end;
  end;
  Result := Copy(FText, FDone + 1, mIndex - FDone - 1);
end;

procedure TAtlasGhostText.Advance(const AText: string);
begin
  FDone := Min(FDone + Length(AText), Length(FText));
end;

function TAtlasGhostText.Finished: Boolean;
begin
  Result := FDone >= Length(FText);
end;

class function TAtlasGhostText.Written(const ABlock, ACurrent: string): Integer;
begin
  Result := 0;
  if (Trim(ACurrent) = '') and ABlock.StartsWith(ACurrent) then
  begin
    Result := Length(ACurrent);
  end;
end;

end.
