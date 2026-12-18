/// <summary>Freigabe absichern (#489): nach "Liste := TStringList.Create;" schlägt die Vervollständigung try…finally
/// mit Free vor.</summary>
/// <remarks>
/// Freigabe absichern (#489): Nach "Liste := TStringList.Create;" schlägt die Vervollständigung try…finally vor.
/// Teil der Vervollständigung (Lsp.Completion).</remarks>
unit Lsp.Completion.Guard;

interface

{$SCOPEDENUMS ON}

uses
  Atlas.Common.Completion.Request,
  Atlas.Common.Completion.Contract;

type
  TCompletionGuard = class
  public
    /// <summary>Nach "Liste := TStringList.Create;" in der Zeile des Cursors „Mit try…finally absichern“ und,
    /// wenn danach noch Zeilen bis zum Routinenende folgen, dieselbe Absicherung bis dorthin; Freigabe nach
    /// Settings.FreeStyle. False, wenn die Anweisung nicht passt (TGuardFree.Check). ANewLine: Ausgelöst durch
    /// Enter am Zeilenende; die Anweisung steht dann in der Zeile davor, und die leere Zeile des Cursors wird
    /// ersetzt.</summary>
    class function GuardItems(ARequest: TCompletionRequest; ANewLine: Boolean;
      out AItems: TCompletionItems): Boolean; static;
    /// <summary>Angefangenes "try" allein in der Zeile nach "Liste := TStringList.Create;" (#3254): dieselbe
    /// Absicherung; die Zeile mit "try" wird ersetzt. Nicht bei Result und Feldern (TGuardFree.Check).</summary>
    class function TypedTryItems(ARequest: TCompletionRequest; out AItems: TCompletionItems): Boolean; static;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Index.Contract,
  Atlas.Common.Configuration.Contract,
  Atlas.Common.Semantics.NameResolver,
  Atlas.Common.Pascal.GuardFree,
  Atlas.Common.Semantics.EnclosingTypes,
  Atlas.Common.Localization.Texts;

type
  /// <summary>Texte der Absicherung in beiden Sprachen (#1458).</summary>
  TGuardText = (NewLine, RoutineEnd, ResultNewLine, ResultRoutineEnd);

const
  cTexts: array[TGuardText] of TAtlasText = (
    (De: 'Mit try…finally absichern'; En: 'Protect with try…finally'),
    (De: 'Bis Routinenende mit try…finally absichern'; En: 'Protect with try…finally up to the end of the routine'),
    (De: 'Mit try…except absichern (Result bei Ausnahme freigeben)';
      En: 'Protect with try…except (free Result on an exception)'),
    (De: 'Bis Routinenende mit try…except absichern'; En: 'Protect with try…except up to the end of the routine'));
  cGuardKeys: array[TGuardText] of string = ('newLine', 'routineEnd', 'newLine', 'routineEnd');
  cGuardScopes: array[TGuardText] of TGuardScope = (TGuardScope.NewLine, TGuardScope.ToRoutineEnd,
    TGuardScope.NewLine, TGuardScope.ToRoutineEnd);

/// <summary>Zeile der Anweisung: die des Cursors, nach Enter die davor (die des Cursors muss dann leer sein);
/// False ohne passende Zeile.</summary>
function StatementLine(ARequest: TCompletionRequest; ANewLine: Boolean; out ALine: Integer): Boolean;
var
  mLines: TArray<string>;
begin
  ALine := ARequest.Position.Line;
  Result := True;
  if ANewLine then
  begin
    mLines := ARequest.Lines;
    ALine := ARequest.Position.Line - 1;
    Result := (ALine >= 0) and (ARequest.Position.Line <= High(mLines)) and
      (Trim(mLines[ARequest.Position.Line]) = '');
  end;
end;

/// <summary>Art des erzeugten Typs: Record oder Interface schließen aus, TComponent-Nachfahren prüfen den Owner.
/// </summary>
function TypeKindFunc(ARequest: TCompletionRequest): TGuardTypeKindFunc;
var
  mUnit: TUnitIndex;
begin
  mUnit := ARequest.UnitIndex;
  Result :=
    function(const ATypeName: string): TGuardTypeKind
    var
      mSymbol: TResolvedSymbol;
    begin
      if not ARequest.Resolver.ResolveTypeFrom(mUnit, ATypeName, mSymbol) then
      begin
        Exit(TGuardTypeKind.Unknown);
      end;
      if mSymbol.SymbolKind <> TIndexSymbolKind.ClassType then
      begin
        Exit(TGuardTypeKind.Other);
      end;
      Result := TGuardTypeKind.Class_;
      if IndexText('TComponent', TypeChain(ARequest.Resolver, mUnit, ATypeName)) >= 0 then
      begin
        Result := TGuardTypeKind.Component;
      end;
    end;
end;

/// <summary>Eintrag für die Absicherung AKind; AText ist der Text, auf den sich AOffer bezieht.</summary>
function GuardItem(ARequest: TCompletionRequest; const AText: string; const AOffer: TGuardOffer;
  AKind: TGuardText): TCompletionItem;
var
  mKind: TGuardText;
begin
  mKind := AKind;
  Result := Default(TCompletionItem);
  Result.Kind := cKindSnippet;
  Result.HasTextEdit := True;
  // Result (#3254): try…except mit Freigabe und raise.
  if AOffer.ForResult then
  begin
    Result.Detail := AOffer.Variable + '.Free; raise';
    mKind := TGuardText(Ord(AKind) + Ord(TGuardText.ResultNewLine));
  end
  else if ARequest.Settings.FreeStyle = TCompletionFreeStyle.FreeAndNil then
  begin
    Result.Detail := 'FreeAndNil(' + AOffer.Variable + ')';
  end
  else
  begin
    Result.Detail := AOffer.Variable + '.Free';
  end;
  Result.Name := cTexts[mKind].Text;
  Result.Guard := cGuardKeys[mKind];
  Result.TextEdit := TGuardFree.Edit(AText, AOffer, cGuardScopes[mKind], ARequest.Settings.FreeStyle);
end;

{ TCompletionGuard }

class function TCompletionGuard.GuardItems(ARequest: TCompletionRequest; ANewLine: Boolean;
  out AItems: TCompletionItems): Boolean;
var
  mOffer: TGuardOffer;
  mLine: Integer;
begin
  AItems := Default(TCompletionItems);
  Result := StatementLine(ARequest, ANewLine, mLine) and
    TGuardFree.Check(ARequest.Tree, ARequest.Text, mLine, TypeKindFunc(ARequest), mOffer);
  if not Result then
  begin
    Exit;
  end;
  if ANewLine then
  begin
    mOffer.BlankLine := ARequest.Position.Line;
  end;
  AItems.Items := [GuardItem(ARequest, ARequest.Text, mOffer, TGuardText.NewLine)];
  if mOffer.CanEnclose then
  begin
    AItems.Items := AItems.Items + [GuardItem(ARequest, ARequest.Text, mOffer, TGuardText.RoutineEnd)];
  end;
end;

/// <summary>Zeile des Cursors enthält nur ein angefangenes "try" (mindestens "tr") und der Cursor steht dahinter.
/// </summary>
function TypedTry(ARequest: TCompletionRequest): Boolean;
var
  mLines: TArray<string>;
  mLine, mWord: string;
begin
  mLines := ARequest.Lines;
  Result := False;
  if (ARequest.Position.Line < 1) or (ARequest.Position.Line > High(mLines)) then
  begin
    Exit;
  end;
  mLine := mLines[ARequest.Position.Line];
  mWord := Trim(Copy(mLine, 1, ARequest.Position.Character));
  Result := (Length(mWord) >= 2) and SameText(mWord, Copy('try', 1, Length(mWord))) and (Trim(Copy(mLine, ARequest.Position.Character + 1,
    MaxInt)) = '');
end;

/// <summary>AText mit Leerzeichen statt der Zeile ALine (gleiche Länge): Die Absicherung sieht dort die leere Zeile
/// nach Enter.</summary>
function BlankedLine(const AText: string; const ALines: TArray<string>; ALine: Integer): string;
var
  mIndex, mStart: Integer;
begin
  mStart := 1;
  for mIndex := 0 to ALine - 1 do
  begin
    mStart := Pos(#10, AText, mStart) + 1;
  end;
  Result := AText;
  for mIndex := mStart to mStart + Length(ALines[ALine]) - 1 do
  begin
    Result[mIndex] := ' ';
  end;
end;

class function TCompletionGuard.TypedTryItems(ARequest: TCompletionRequest; out AItems: TCompletionItems): Boolean;
var
  mOffer: TGuardOffer;
  mText: string;
  mIndex: Integer;
begin
  AItems := Default(TCompletionItems);
  Result := TypedTry(ARequest);
  if not Result then
  begin
    Exit;
  end;
  mText := BlankedLine(ARequest.Text, ARequest.Lines, ARequest.Position.Line);
  Result := TGuardFree.Check(ARequest.Tree, mText, ARequest.Position.Line - 1, TypeKindFunc(ARequest), mOffer);
  if not Result then
  begin
    Exit;
  end;
  mOffer.BlankLine := ARequest.Position.Line;
  AItems.Items := [GuardItem(ARequest, mText, mOffer, TGuardText.NewLine)];
  if mOffer.CanEnclose then
  begin
    AItems.Items := AItems.Items + [GuardItem(ARequest, mText, mOffer, TGuardText.RoutineEnd)];
  end;
  // Der Editor filtert nach dem getippten Wort.
  for mIndex := 0 to High(AItems.Items) do
  begin
    AItems.Items[mIndex].FilterText := 'try';
  end;
end;

initialization
  TAtlasTextTables.Add('Lsp.Completion.Guard', cTexts);

end.
