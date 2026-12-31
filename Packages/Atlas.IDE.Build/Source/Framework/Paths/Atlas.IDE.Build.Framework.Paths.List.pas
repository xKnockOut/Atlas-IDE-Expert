/// <summary>Pfadlisten der Projektoptionen und der IDE: Zerlegen, Vergleichen, Prüfen und relativ machen, ohne VCL und
/// OTA.</summary>
/// <remarks>
/// Pfadlisten der Projektoptionen und der IDE (#781): Suchpfad (DCC_UnitSearchPath) und Bibliothekspfad, reine Logik
/// ohne VCL, Open Tools API und Platte (Makros und Ordner kommen als Funktionen vom Aufrufer):
/// - Zerlegen und Zusammensetzen der Liste ("a;b;c", auch aus der Zwischenablage mit Zeilenumbrüchen),
/// - Vergleichsschlüssel: Schreibweise, abschließender Trenner, "." und ".." und die Art des Trenners zählen nicht,
/// - Prüfung je Eintrag: aufgelöster Pfad, vorhanden, fehlt, nur .dcu/.dcp, leer, Makro unbekannt, geerbt, doppelt,
/// - Relativ machen (auch mit ".."), Einfügen, Entfernen, Verschieben und der Vergleich vorher/nachher.
/// Der Eintrag $(DCC_UnitSearchPath) in der Liste einer Konfiguration steht für die Liste der Ebene darüber; er
/// bleibt erhalten und gilt als geerbt, nicht als Makro ohne Wert. Pfade schreibt die Unit mit "\" (Delphi unter
/// Windows); ein POSIX-Anfang ("/") bleibt bei "/".
/// </remarks>
unit Atlas.IDE.Build.Framework.Paths.List;

interface

uses
  System.SysUtils,
  Atlas.IDE.Build.Framework.Paths.Contract;

type
  TAtlasPathList = class
  public
    /// <summary>Zerlegt AText an ";" und Zeilenumbrüchen; entfernt Leerraum, umschließende Anführungszeichen und
    /// leere Einträge.</summary>
    class function Split(const AText: string): TArray<string>; static;
    /// <summary>Setzt die Einträge mit ";" zusammen.</summary>
    class function Join(const AEntries: TArray<string>): string; static;
    /// <summary>Schlüssel zum Vergleichen: ohne Beachtung der Schreibweise, des abschließenden Trenners, von
    /// "." und ".." und der Art des Trenners.</summary>
    class function KeyOf(const AText: string): string; static;
    /// <summary>Stelle des Eintrags mit demselben Schlüssel (ab 0); -1 ohne.</summary>
    class function IndexOf(const AEntries: TArray<string>; const AText: string): Integer; static;
    /// <summary>Steht AText (nach KeyOf) in der Liste?</summary>
    class function Contains(const AEntries: TArray<string>; const AText: string): Boolean; static;
    /// <summary>Ist AText der Verweis auf die Ebene darüber ($(AOption))?</summary>
    class function IsInherit(const AText, AOption: string): Boolean; static;
    /// <summary>Enthält AText ein Makro $(…)?</summary>
    class function HasMacro(const AText: string): Boolean; static;
    /// <summary>Prüft jeden Eintrag: AInherit = Name der Option, deren Verweis als geerbt gilt ('' = keiner).
    /// </summary>
    class function Analyse(const AEntries: TArray<string>; const AInherit: string; const AExpand: TAtlasPathExpand;
      const AProbe: TAtlasPathProbe): TAtlasPathEntries; static;
    /// <summary>AFolder → APath als relativer Pfad mit "\" (mit "/" bei POSIX-Pfaden), auch mit "..". APath bleibt
    /// bei verschiedenen Laufwerken oder wenn einer der Pfade nicht absolut ist.</summary>
    class function Relative(const AFolder, APath: string): string; static;
    /// <summary>Macht AText relativ zu AFolder; False, wenn AText ein Makro enthält, schon relativ ist oder sich
    /// nicht relativ schreiben lässt.</summary>
    class function MakeRelative(const AFolder, AText: string; out ARelative: string): Boolean; static;
    /// <summary>Fügt AText an Stelle AIndex (ab 0; außerhalb der Liste = am Ende) ein.</summary>
    class function Insert(const AEntries: TArray<string>; const AText: string; AIndex: Integer): TArray<string>;
      static;
    /// <summary>Entfernt den Eintrag an Stelle AIndex.</summary>
    class function Delete(const AEntries: TArray<string>; AIndex: Integer): TArray<string>; static;
    /// <summary>Entfernt alle Einträge mit dem Schlüssel von AText.</summary>
    class function DeleteText(const AEntries: TArray<string>; const AText: string): TArray<string>; static;
    /// <summary>Verschiebt den Eintrag von AFrom nach ATo (beide ab 0, begrenzt auf die Liste).</summary>
    class function Move(const AEntries: TArray<string>; AFrom, ATo: Integer): TArray<string>; static;
    /// <summary>Vergleicht ABefore mit AAfter nach Schlüsseln.</summary>
    class function Compare(const ABefore, AAfter: TArray<string>): TAtlasPathChange; static;
    /// <summary>Haben beide Listen dieselben Einträge in derselben Reihenfolge (Text für Text)?</summary>
    class function SameList(const A, B: TArray<string>): Boolean; static;
  end;

implementation

uses
  System.StrUtils,
  System.Generics.Collections,
  Atlas.Text.PathKeys;

const
  cMacroStart = '$(';
  cMacroEnd = ')';
  cQuote = '"';
  cParent = '..';
  cHere = '.';
  cBackslash = '\';
  cSlash = '/';
  cDriveColon = ':';
  cDriveLength = 2;
  /// <summary>Ein Pfad "\\server\share\…" hat vor dem ersten Ordner vier Teile: '', '', Server, Share.</summary>
  cUncParts = 4;
  /// <summary>Teile, die ".." bei "\\server\share" nicht wegnimmt: Server und Share.</summary>
  cUncProtected = 2;

/// <summary>APath mit "\" statt "/" und ohne Leerraum an den Rändern.</summary>
function Backslashed(const APath: string): string;
begin
  Result := StringReplace(Trim(APath), cSlash, cBackslash, [rfReplaceAll]);
end;

function HasDrive(const APath: string): Boolean;
begin
  Result := (Length(APath) >= cDriveLength) and (APath[cDriveLength] = cDriveColon);
end;

/// <summary>Beginnt APath (mit "\") mit einem Laufwerk oder "\"?</summary>
function IsRooted(const APath: string): Boolean;
begin
  Result := HasDrive(APath) or APath.StartsWith(cBackslash);
end;

/// <summary>Zahl der Teile am Anfang, die ".." nicht wegnimmt: Laufwerk bzw. Server und Share.</summary>
function ProtectedParts(const APath: string): Integer;
begin
  Result := 0;
  if HasDrive(APath) then
  begin
    Result := 1;
  end
  else if APath.StartsWith(cBackslash + cBackslash) then
  begin
    Result := cUncProtected;
  end;
end;

/// <summary>Nimmt den Teil APart auf: "." und leere Teile fallen weg, ".." nimmt den letzten Teil zurück. Bei einem
/// relativen Pfad bleibt es stehen, wenn nichts davor steht; an der Wurzel fällt es weg.</summary>
procedure AddPart(AParts: TList<string>; const APart: string; AProtected: Integer; ARooted: Boolean);
begin
  if (APart = '') or (APart = cHere) then
  begin
    Exit;
  end;
  if APart <> cParent then
  begin
    AParts.Add(APart);
  end
  else if (AParts.Count > AProtected) and (AParts.Last <> cParent) then
  begin
    AParts.Delete(AParts.Count - 1);
  end
  else if not ARooted then
  begin
    AParts.Add(APart);
  end;
end;

/// <summary>Teile von APath (mit "\") ohne Wurzel; ein Laufwerk bleibt als "C:" vorn, "\\server\share" als Server
/// und Share.</summary>
function PartsOf(const APath: string): TArray<string>;
var
  mParts: TList<string>;
  mPart: string;
  mProtected: Integer;
  mRooted: Boolean;
begin
  mProtected := ProtectedParts(APath);
  mRooted := IsRooted(APath);
  mParts := TList<string>.Create;
  try
    for mPart in APath.Split([cBackslash]) do
    begin
      AddPart(mParts, mPart, mProtected, mRooted);
    end;
    Result := mParts.ToArray;
  finally
    mParts.Free;
  end;
end;

/// <summary>Der Pfad mit "\" ohne "." und ".." und ohne abschließenden Trenner; "\\" und "\" bleiben vorn.</summary>
function CleanPath(const APath: string): string;
var
  mText: string;
begin
  mText := Backslashed(APath);
  Result := string.Join(cBackslash, PartsOf(mText));
  if mText.StartsWith(cBackslash + cBackslash) then
  begin
    Result := cBackslash + cBackslash + Result;
  end
  else if mText.StartsWith(cBackslash) then
  begin
    Result := cBackslash + Result;
  end;
end;

/// <summary>Teile von APath mit führendem '' bei "\\" (zwei) und "\" bzw. "/" (eins): So vergleicht CommonParts
/// Wurzeln.</summary>
function RootedParts(const APath: string): TArray<string>;
var
  mText: string;
begin
  mText := Backslashed(APath);
  Result := PartsOf(mText);
  if mText.StartsWith(cBackslash + cBackslash) then
  begin
    Result := TArray<string>.Create('', '') + Result;
  end
  else if mText.StartsWith(cBackslash) then
  begin
    Result := TArray<string>.Create('') + Result;
  end;
end;

/// <summary>Text ohne umschließende Anführungszeichen.</summary>
function Unquoted(const AText: string): string;
begin
  Result := AText;
  if (Length(Result) >= 2) and (Result[1] = cQuote) and (Result[Length(Result)] = cQuote) then
  begin
    Result := Trim(Copy(Result, 2, Length(Result) - 2));
  end;
end;

{ TAtlasPathList }

class function TAtlasPathList.Split(const AText: string): TArray<string>;
var
  mItems: TList<string>;
  mItem: string;
begin
  mItems := TList<string>.Create;
  try
    // Ein Windows-Zeilenumbruch #13#10 ergibt zwei Trenner; die leere Stelle dazwischen fällt weg.
    for mItem in AText.Split([';', #13, #10]) do
    begin
      if Unquoted(Trim(mItem)) <> '' then
      begin
        mItems.Add(Unquoted(Trim(mItem)));
      end;
    end;
    Result := mItems.ToArray;
  finally
    mItems.Free;
  end;
end;

class function TAtlasPathList.Join(const AEntries: TArray<string>): string;
begin
  Result := string.Join(';', AEntries);
end;

class function TAtlasPathList.KeyOf(const AText: string): string;
begin
  Result := LowerCase(CleanPath(AText));
end;

class function TAtlasPathList.IndexOf(const AEntries: TArray<string>; const AText: string): Integer;
var
  mKey: string;
  mIndex: Integer;
begin
  mKey := KeyOf(AText);
  for mIndex := 0 to High(AEntries) do
  begin
    if KeyOf(AEntries[mIndex]) = mKey then
    begin
      Exit(mIndex);
    end;
  end;
  Result := -1;
end;

class function TAtlasPathList.Contains(const AEntries: TArray<string>; const AText: string): Boolean;
begin
  Result := IndexOf(AEntries, AText) >= 0;
end;

class function TAtlasPathList.IsInherit(const AText, AOption: string): Boolean;
begin
  Result := (AOption <> '') and SameText(Trim(AText), cMacroStart + AOption + cMacroEnd);
end;

class function TAtlasPathList.HasMacro(const AText: string): Boolean;
begin
  Result := Pos(cMacroStart, AText) > 0;
end;

/// <summary>Zustand eines Ordners, der aufgelöst werden konnte.</summary>
function StateOfFacts(const AFacts: TAtlasPathFolderFacts): TAtlasPathState;
begin
  if not AFacts.Exists then
  begin
    Result := TAtlasPathState.Missing;
  end
  else if AFacts.Sources > 0 then
  begin
    Result := TAtlasPathState.Present;
  end
  else if AFacts.Binaries > 0 then
  begin
    Result := TAtlasPathState.OnlyBinary;
  end
  else
  begin
    Result := TAtlasPathState.Empty;
  end;
end;

/// <summary>Prüft einen Eintrag ohne den Vergleich mit den anderen.</summary>
function DescribeEntry(ANumber: Integer; const AText, AInherit: string; const AExpand: TAtlasPathExpand;
  const AProbe: TAtlasPathProbe): TAtlasPathEntry;
begin
  Result := Default(TAtlasPathEntry);
  Result.Number := ANumber;
  Result.Text := AText;
  if TAtlasPathList.IsInherit(AText, AInherit) then
  begin
    Result.State := TAtlasPathState.FromParent;
  end
  else if Assigned(AExpand) and Assigned(AProbe) and AExpand(AText, Result.Resolved) and (Result.Resolved <> '') then
  begin
    Result.Facts := AProbe(Result.Resolved);
    Result.State := StateOfFacts(Result.Facts);
  end
  else
  begin
    Result.Resolved := '';
    Result.State := TAtlasPathState.Unresolved;
  end;
end;

/// <summary>Schlüssel, unter dem der Eintrag als doppelt gilt: der aufgelöste Pfad, sonst der Text; '' bei geerbt.
/// </summary>
function DuplicateKey(const AEntry: TAtlasPathEntry): string;
begin
  Result := '';
  if AEntry.State = TAtlasPathState.FromParent then
  begin
    Exit;
  end;
  if AEntry.Resolved <> '' then
  begin
    Result := TAtlasPathList.KeyOf(AEntry.Resolved);
  end
  else
  begin
    Result := TAtlasPathList.KeyOf(AEntry.Text);
  end;
end;

class function TAtlasPathList.Analyse(const AEntries: TArray<string>; const AInherit: string;
  const AExpand: TAtlasPathExpand; const AProbe: TAtlasPathProbe): TAtlasPathEntries;
var
  mFirst: TDictionary<string, Integer>;
  mIndex, mSeen: Integer;
  mKey: string;
begin
  SetLength(Result, Length(AEntries));
  mFirst := TDictionary<string, Integer>.Create;
  try
    for mIndex := 0 to High(AEntries) do
    begin
      Result[mIndex] := DescribeEntry(mIndex + 1, AEntries[mIndex], AInherit, AExpand, AProbe);
      mKey := DuplicateKey(Result[mIndex]);
      if mKey = '' then
      begin
        Continue;
      end;
      if mFirst.TryGetValue(mKey, mSeen) then
      begin
        Result[mIndex].DuplicateOf := mSeen;
      end
      else
      begin
        mFirst.Add(mKey, mIndex + 1);
      end;
    end;
  finally
    mFirst.Free;
  end;
end;

/// <summary>Trenner, mit dem Relative schreibt: "/" bei POSIX-Pfaden, sonst "\".</summary>
function SeparatorOf(const AFolder: string): string;
begin
  if StartsStr(cSlash, AFolder) then
  begin
    Result := cSlash;
  end
  else
  begin
    Result := cBackslash;
  end;
end;

/// <summary>Zahl der Teile, die die Pfade gemeinsam haben; 0, wenn sie nicht auf derselben Wurzel liegen (anderes
/// Laufwerk, anderer Server oder anderes Share).</summary>
function CommonParts(const AFolder, APath: TArray<string>): Integer;
var
  mLimit: Integer;
begin
  Result := 0;
  mLimit := Length(AFolder);
  if Length(APath) < mLimit then
  begin
    mLimit := Length(APath);
  end;
  while (Result < mLimit) and TPathKeys.Same(AFolder[Result], APath[Result]) do
  begin
    Inc(Result);
  end;
  if (Length(AFolder) > 1) and (AFolder[0] = '') and (AFolder[1] = '') and (Result < cUncParts) then
  begin
    Result := 0;
  end;
end;

class function TAtlasPathList.Relative(const AFolder, APath: string): string;
var
  mFolder, mPath: TArray<string>;
  mCommon, mIndex: Integer;
  mParts: TList<string>;
begin
  Result := APath;
  if not (IsRooted(Backslashed(AFolder)) and IsRooted(Backslashed(APath))) then
  begin
    Exit;
  end;
  mFolder := RootedParts(AFolder);
  mPath := RootedParts(APath);
  mCommon := CommonParts(mFolder, mPath);
  if mCommon = 0 then
  begin
    Exit;
  end;
  mParts := TList<string>.Create;
  try
    for mIndex := mCommon to High(mFolder) do
    begin
      mParts.Add(cParent);
    end;
    for mIndex := mCommon to High(mPath) do
    begin
      mParts.Add(mPath[mIndex]);
    end;
    if mParts.Count = 0 then
    begin
      mParts.Add(cHere);
    end;
    Result := string.Join(SeparatorOf(AFolder), mParts.ToArray);
  finally
    mParts.Free;
  end;
end;

class function TAtlasPathList.MakeRelative(const AFolder, AText: string; out ARelative: string): Boolean;
begin
  ARelative := AText;
  Result := not HasMacro(AText) and IsRooted(Backslashed(AText)) and IsRooted(Backslashed(AFolder));
  if Result then
  begin
    ARelative := Relative(AFolder, Trim(AText));
    Result := ARelative <> Trim(AText);
  end;
end;

class function TAtlasPathList.Insert(const AEntries: TArray<string>; const AText: string; AIndex: Integer):
  TArray<string>;
var
  mIndex: Integer;
begin
  mIndex := AIndex;
  if (mIndex < 0) or (mIndex > Length(AEntries)) then
  begin
    mIndex := Length(AEntries);
  end;
  Result := Copy(AEntries, 0, mIndex) + TArray<string>.Create(AText) + Copy(AEntries, mIndex, Length(AEntries));
end;

class function TAtlasPathList.Delete(const AEntries: TArray<string>; AIndex: Integer): TArray<string>;
begin
  if (AIndex < 0) or (AIndex > High(AEntries)) then
  begin
    Exit(Copy(AEntries, 0, Length(AEntries)));
  end;
  Result := Copy(AEntries, 0, AIndex) + Copy(AEntries, AIndex + 1, Length(AEntries));
end;

class function TAtlasPathList.DeleteText(const AEntries: TArray<string>; const AText: string): TArray<string>;
var
  mKey, mEntry: string;
begin
  mKey := KeyOf(AText);
  Result := nil;
  for mEntry in AEntries do
  begin
    if KeyOf(mEntry) <> mKey then
    begin
      Result := Result + TArray<string>.Create(mEntry);
    end;
  end;
end;

class function TAtlasPathList.Move(const AEntries: TArray<string>; AFrom, ATo: Integer): TArray<string>;
var
  mTarget: Integer;
begin
  Result := Copy(AEntries, 0, Length(AEntries));
  if (AFrom < 0) or (AFrom > High(AEntries)) then
  begin
    Exit;
  end;
  mTarget := ATo;
  if mTarget < 0 then
  begin
    mTarget := 0;
  end;
  if mTarget > High(AEntries) then
  begin
    mTarget := High(AEntries);
  end;
  Result := Delete(AEntries, AFrom);
  Result := Insert(Result, AEntries[AFrom], mTarget);
end;

/// <summary>Schlüssel aller Einträge von AEntries.</summary>
function KeysOf(const AEntries: TArray<string>): TArray<string>;
var
  mIndex: Integer;
begin
  SetLength(Result, Length(AEntries));
  for mIndex := 0 to High(AEntries) do
  begin
    Result[mIndex] := TAtlasPathList.KeyOf(AEntries[mIndex]);
  end;
end;

/// <summary>Zahl der verschiedenen Schlüssel aus AKeys, die nicht in AOther stehen.</summary>
function CountMissing(const AKeys, AOther: TArray<string>): Integer;
var
  mSeen: TDictionary<string, Boolean>;
  mKey: string;
begin
  Result := 0;
  mSeen := TDictionary<string, Boolean>.Create;
  try
    for mKey in AOther do
    begin
      mSeen.AddOrSetValue(mKey, True);
    end;
    for mKey in AKeys do
    begin
      if not mSeen.ContainsKey(mKey) then
      begin
        Inc(Result);
        mSeen.Add(mKey, True);
      end;
    end;
  finally
    mSeen.Free;
  end;
end;

class function TAtlasPathList.SameList(const A, B: TArray<string>): Boolean;
var
  mIndex: Integer;
begin
  Result := Length(A) = Length(B);
  for mIndex := 0 to High(A) do
  begin
    if not Result then
    begin
      Break;
    end;
    Result := A[mIndex] = B[mIndex];
  end;
end;

class function TAtlasPathList.Compare(const ABefore, AAfter: TArray<string>): TAtlasPathChange;
var
  mBefore, mAfter: TArray<string>;
begin
  mBefore := KeysOf(ABefore);
  mAfter := KeysOf(AAfter);
  Result := Default(TAtlasPathChange);
  Result.Added := CountMissing(mAfter, mBefore);
  Result.Removed := CountMissing(mBefore, mAfter);
  Result.Reordered := (Result.Added = 0) and (Result.Removed = 0) and not SameList(mBefore, mAfter);
end;

end.
