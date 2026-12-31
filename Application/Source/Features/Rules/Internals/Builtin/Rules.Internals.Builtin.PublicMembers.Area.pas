/// <summary>Suchbereich von unused-public-member: Units und Formulare der Projekte und was ihre Dateien über Namen
/// sagen, unabhängig von der geprüften Unit.</summary>
/// <remarks>
/// Suchbereich von unused-public-member, soweit er nicht von der geprüften Unit abhängt: die Units und Formulare der
/// Projekte, die Kandidaten je Name aus dem Wortindex (TPublicMemberFiles), die Namen je Datei (TPublicMemberNames) und
/// die Dateien, die Klassen registrieren.
///
/// Im Editor können sich die anderen Dateien zwischen zwei Prüfungen ändern: Dort entsteht der Suchbereich je Prüfung
/// neu; den Vorrat der Namen (TPublicMemberNames) teilen sich alle Prüfungen, er prüft jeden Text gegen seine
/// Prüfsumme. Ein Lauf, der jede Datei einmal prüft (--check, ICheckMemory.ChecksFilesAgain False), liest die Dateien
/// nur einmal und legt den ganzen Suchbereich für die nächste Unit derselben Projekte ab (KeyOf). Gemessen (22.12.2026,
/// Nachbau mit 800 Formularen, Lauf nach einer Änderung in einer Unit): Vorher las die Regel für jede Unit alle
/// Formulare des Projekts neu; das waren zwei Drittel der Zeit des ganzen Laufs.
///
/// Nicht threadsicher: Ein Lauf nimmt den Suchbereich aus dem Gedächtnis (Take) und legt ihn danach zurück
/// (Keep).</remarks>
unit Rules.Internals.Builtin.PublicMembers.Area;

interface

uses
  System.Generics.Collections,
  Atlas.Common.Index.Contract,
  Atlas.Common.Pascal.Contract,
  Atlas.Common.Projects.Contract.Group,
  Rules.Internals.Builtin.PublicMembers.Files;

type
  /// <summary>Eine Unit im Suchbereich.</summary>
  TSearchFile = record
    FileName: string;
    /// <summary>Gehört nur zu Testprojekten.</summary>
    OnlyTests: Boolean;
    /// <summary>Name des ersten Testprojekts für die Meldung.</summary>
    TestProject: string;
  end;

  /// <summary>Suchbereich über die Dateien der Projekte, ohne Bezug auf die geprüfte Unit.</summary>
  TPublicMemberArea = class
  public const
    /// <summary>Schlüssel im Gedächtnis eines Laufs, der jede Datei einmal prüft.</summary>
    cMemoryKey = 'unused-public-member:area';
  private
    FIndex: ISymbolIndex;
    FProjectFiles: IProjectGroupFiles;
    FRunNames: TPublicMemberRunNames;
    FFiles: TList<TSearchFile>;
    FForms: TList<string>;
    // Kandidaten je Name aus dem Wortindex; nil bis zum ersten Bedarf.
    FCandidates: TPublicMemberFiles;
    // Dateien, die einen Registrieraufruf nennen; nil, solange nicht gesucht. Einmal je Suchbereich statt je Klasse:
    // Sonst fragt jede Klasse alle Dateien des Projekts erneut ab.
    FRegisterFiles: TList<TSearchFile>;
    // Dateien, bei denen der Index nicht sicher sagt, ob sie einen Registrieraufruf nennen.
    FRegisterUnknown: TList<string>;
    FFormsRead: Boolean;
    FFormUnreadable: Boolean;
    /// <summary>Nimmt die Unit ASource des Projekts AProject auf; ASeen: TPathKeys.KeyOf(Pfad) → Platz.</summary>
    procedure AddSource(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject; const ASource: string);
    /// <summary>Nimmt die Formulardateien von AProject auf, jede einmal.</summary>
    procedure AddForms(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject);
    /// <summary>Sammelt die Units und Formulare von AProjects.</summary>
    procedure Collect(const AProjects: TArray<TGroupProject>);
    /// <summary>Text der Datei AFile von der Platte bzw. aus dem Editor.</summary>
    function ReadText(const AFile: string; out AText: string): Boolean;
    /// <summary>Nennt AFile einen der Registrieraufrufe? AUnknown: für einen ist es nicht sicher.</summary>
    function MentionsRegisterCall(const AFile: string; out AUnknown: Boolean): Boolean;
    /// <summary>Sucht einmal die Dateien mit Registrieraufruf (FRegisterFiles, FRegisterUnknown).</summary>
    procedure FindRegisterFiles;
    /// <summary>Sammelt die Dateien mit einem Registrierungsaufruf in AFiles und die, bei denen das nicht zu klären
    /// ist, in AUnknown.</summary>
    procedure CollectRegisterFiles(AFiles: TList<TSearchFile>; AUnknown: TList<string>);
    /// <summary>Registriert AFile die Klasse AShort? Nicht lesbar zählt als ja.</summary>
    function FileRegisters(const AFile, AShort: string): Boolean;
  public
    /// <summary>Suchbereich über die Projekte AProjects mit dem Vorrat ANames, der dem Aufrufer gehört. Vor der ersten
    /// Frage Bind aufrufen.</summary>
    constructor Create(const AProjects: TArray<TGroupProject>; ANames: TPublicMemberNames);
    destructor Destroy; override;
    /// <summary>Kennung der Projekte AProjects für das Gedächtnis eines Laufs; deren Dateilisten ändern sich in ihm
    /// nicht.</summary>
    class function KeyOf(const AProjects: TArray<TGroupProject>): string; static;
    /// <summary>Fragt ab jetzt AIndex und liest über AProjectFiles, die Dienste des laufenden Laufs; nil für beide,
    /// solange der Suchbereich im Gedächtnis liegt, damit er keinen fremden Lauf am Leben hält.</summary>
    procedure Bind(const AIndex: ISymbolIndex; const AProjectFiles: IProjectGroupFiles);
    /// <summary>Plätze in Files, in denen einer der Namen ANames stehen kann; ohne Wortindex alle.</summary>
    function FilesNaming(const ANames: TArray<string>): TArray<Integer>;
    /// <summary>Steht AName in einer Formulardatei des Suchbereichs (Objekt, Ereignis)?</summary>
    function InForms(const AName: string): Boolean;
    /// <summary>Kommt AName als String-Literal ('Name') in einer anderen Datei als AOwnFile vor?</summary>
    function InStrings(const AName, AOwnFile: string): Boolean;
    /// <summary>Ist eine Formulardatei des Suchbereichs nicht lesbar?</summary>
    function FormUnreadable: Boolean;
    /// <summary>Registriert eine andere Datei als AOwnFile die Klasse AShort (RegisterComponents, RegisterClass,
    /// RegisterClasses)? Dateien, die nicht lesbar sind oder über die der Index nichts sagt, zählen als ja.</summary>
    function Registers(const AShort, AOwnFile: string): Boolean;
    /// <summary>Units der Projekte; Plätze wie in FilesNaming.</summary>
    property Files: TList<TSearchFile> read FFiles;
    /// <summary>Formulardateien (.dfm/.fmx) der Projekte.</summary>
    property Forms: TList<string> read FForms;
  end;

/// <summary>Nennt ein Aufruf RegisterComponents, RegisterClass oder RegisterClasses in ATokens die Klasse
/// AClass?</summary>
function RegistersIn(const ATokens: TArray<TPascalToken>; const AClass: string): Boolean;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  Atlas.Common.Pascal.SyntaxTree,
  Atlas.Common.Pascal.TreeCache,
  Atlas.Text.Names,
  Atlas.Text.PathKeys;

const
  /// <summary>Aufrufe, die Klassen für Streaming und Objektinspektor bekannt machen.</summary>
  cRegisterCalls: array[0..2] of string = ('RegisterComponents', 'RegisterClass', 'RegisterClasses');

/// <summary>Steht bei AIndex ein Aufruf RegisterComponents, RegisterClass oder RegisterClasses mit Klammer?</summary>
function IsRegisterCall(const ATokens: TArray<TPascalToken>; AIndex: Integer): Boolean;
begin
  Result := (ATokens[AIndex].Kind = TPascalTokenKind.Identifier) and
    (IndexText(TTextNames.WithoutAmpersand(ATokens[AIndex].Text), cRegisterCalls) >= 0) and
    ATokens[AIndex + 1].IsSymbol('(');
end;

/// <summary>Nennen die Argumente ab der öffnenden Klammer bei AOpen bis zur schließenden die Klasse AClass?
/// RegisterComponents('Seite', [TA, TB]), RegisterClass(TA).</summary>
function ArgumentsName(const ATokens: TArray<TPascalToken>; AOpen: Integer; const AClass: string): Boolean;
var
  mAt, mDepth: Integer;
begin
  Result := False;
  mDepth := 0;
  mAt := AOpen;
  while not Result and (mAt <= High(ATokens)) do
  begin
    if ATokens[mAt].IsSymbol('(') then
    begin
      Inc(mDepth);
    end
    else if ATokens[mAt].IsSymbol(')') then
    begin
      Dec(mDepth);
      if mDepth = 0 then
      begin
        Exit;
      end;
    end
    else
    begin
      Result := (ATokens[mAt].Kind = TPascalTokenKind.Identifier) and
        SameText(TTextNames.WithoutAmpersand(ATokens[mAt].Text), AClass);
    end;
    Inc(mAt);
  end;
end;

function RegistersIn(const ATokens: TArray<TPascalToken>; const AClass: string): Boolean;
var
  mIndex: Integer;
begin
  for mIndex := 0 to High(ATokens) - 1 do
  begin
    if IsRegisterCall(ATokens, mIndex) and ArgumentsName(ATokens, mIndex + 1, AClass) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

{ TPublicMemberArea }

constructor TPublicMemberArea.Create(const AProjects: TArray<TGroupProject>; ANames: TPublicMemberNames);
begin
  inherited Create;
  FRunNames := TPublicMemberRunNames.Create(ANames, ReadText);
  FFiles := TList<TSearchFile>.Create;
  FForms := TList<string>.Create;
  Collect(AProjects);
end;

destructor TPublicMemberArea.Destroy;
begin
  FRegisterUnknown.Free;
  FRegisterFiles.Free;
  FCandidates.Free;
  FForms.Free;
  FFiles.Free;
  FRunNames.Free;
  inherited;
end;

class function TPublicMemberArea.KeyOf(const AProjects: TArray<TGroupProject>): string;
var
  mProject: TGroupProject;
begin
  Result := '';
  for mProject in AProjects do
  begin
    Result := Result + TPathKeys.KeyOf(mProject.FileName) + '|';
  end;
end;

procedure TPublicMemberArea.Bind(const AIndex: ISymbolIndex; const AProjectFiles: IProjectGroupFiles);
begin
  FIndex := AIndex;
  FProjectFiles := AProjectFiles;
end;

function TPublicMemberArea.ReadText(const AFile: string; out AText: string): Boolean;
begin
  Result := FProjectFiles.ReadText(AFile, AText);
end;

procedure TPublicMemberArea.AddSource(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject;
  const ASource: string);
var
  mEntry: TSearchFile;
  mPosition: Integer;
begin
  if ASeen.TryGetValue(TPathKeys.KeyOf(ASource), mPosition) then
  begin
    // Gehört die Datei auch zu einem Projekt, das kein Test ist, zählt sie normal.
    if not AProject.IsTest then
    begin
      mEntry := FFiles[mPosition];
      mEntry.OnlyTests := False;
      mEntry.TestProject := '';
      FFiles[mPosition] := mEntry;
    end;
    Exit;
  end;
  mEntry := Default(TSearchFile);
  mEntry.FileName := ASource;
  mEntry.OnlyTests := AProject.IsTest;
  if AProject.IsTest then
  begin
    mEntry.TestProject := ChangeFileExt(ExtractFileName(AProject.FileName), '');
  end;
  ASeen.Add(TPathKeys.KeyOf(ASource), FFiles.Count);
  FFiles.Add(mEntry);
end;

procedure TPublicMemberArea.AddForms(ASeen: TDictionary<string, Integer>; const AProject: TGroupProject);
var
  mForm: string;
begin
  // Über ASeen statt FForms.Contains: Die Liste je Formular linear zu durchsuchen war quadratisch.
  for mForm in AProject.Forms do
  begin
    if not ASeen.ContainsKey('F|' + TPathKeys.KeyOf(mForm)) then
    begin
      ASeen.Add('F|' + TPathKeys.KeyOf(mForm), FForms.Count);
      FForms.Add(mForm);
    end;
  end;
end;

procedure TPublicMemberArea.Collect(const AProjects: TArray<TGroupProject>);
var
  mSeen: TDictionary<string, Integer>;
  mProject: TGroupProject;
  mSource: string;
begin
  mSeen := TDictionary<string, Integer>.Create;
  try
    for mProject in AProjects do
    begin
      for mSource in mProject.Sources do
      begin
        AddSource(mSeen, mProject, mSource);
      end;
      AddForms(mSeen, mProject);
    end;
  finally
    mSeen.Free;
  end;
end;

function TPublicMemberArea.FilesNaming(const ANames: TArray<string>): TArray<Integer>;
var
  mNames: TArray<string>;
  mPlace: Integer;
begin
  if FCandidates = nil then
  begin
    SetLength(mNames, FFiles.Count);
    for mPlace := 0 to FFiles.Count - 1 do
    begin
      mNames[mPlace] := FFiles[mPlace].FileName;
    end;
    FCandidates := TPublicMemberFiles.Create(mNames);
  end;
  if not FCandidates.Candidates(FIndex, ANames, Result) then
  begin
    SetLength(Result, FFiles.Count);
    for mPlace := 0 to FFiles.Count - 1 do
    begin
      Result[mPlace] := mPlace;
    end;
  end;
end;

function TPublicMemberArea.InForms(const AName: string): Boolean;
var
  mForm, mUpper: string;
begin
  // Namen je Formular einmal ausgewertet (TPublicMemberNames), statt je Mitglied jeden Formulartext zu durchsuchen.
  mUpper := UpperCase(AName);
  for mForm in FForms do
  begin
    if FRunNames.InForm(mForm, mUpper) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TPublicMemberArea.InStrings(const AName, AOwnFile: string): Boolean;
var
  mEntry: TSearchFile;
  mLiteral: string;
begin
  // String-Literale je Unit einmal ausgewertet (TPublicMemberNames), statt je Mitglied jeden Text zu durchsuchen.
  mLiteral := UpperCase('''' + AName + '''');
  for mEntry in FFiles do
  begin
    if FRunNames.InLiterals(mEntry.FileName, mLiteral) and not TPathKeys.Same(mEntry.FileName, AOwnFile) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

function TPublicMemberArea.FormUnreadable: Boolean;
var
  mForm: string;
begin
  if not FFormsRead then
  begin
    for mForm in FForms do
    begin
      if not FRunNames.FormReadable(mForm) then
      begin
        FFormUnreadable := True;
        Break;
      end;
    end;
    // Erst jetzt: Nach einer Ausnahme beim Lesen fragt der nächste Aufruf neu.
    FFormsRead := True;
  end;
  Result := FFormUnreadable;
end;

function TPublicMemberArea.MentionsRegisterCall(const AFile: string; out AUnknown: Boolean): Boolean;
var
  mCall: string;
begin
  Result := False;
  AUnknown := False;
  for mCall in cRegisterCalls do
  begin
    case FProjectFiles.NameIn(AFile, mCall) of
      TNameAnswer.Present:
        Result := True;
      TNameAnswer.Unknown:
        AUnknown := True;
    else
      // Übrige Werte bewusst ohne Wirkung.
    end;
  end;
end;

procedure TPublicMemberArea.FindRegisterFiles;
var
  mFiles: TList<TSearchFile>;
  mUncertain: TList<string>;
begin
  mFiles := TList<TSearchFile>.Create;
  mUncertain := TList<string>.Create;
  try
    CollectRegisterFiles(mFiles, mUncertain);
    // Erst die fertigen Listen: Nach einer Ausnahme sucht der nächste Aufruf neu.
    FRegisterFiles := mFiles;
    FRegisterUnknown := mUncertain;
    mFiles := nil;
    mUncertain := nil;
  finally
    mUncertain.Free;
    mFiles.Free;
  end;
end;

procedure TPublicMemberArea.CollectRegisterFiles(AFiles: TList<TSearchFile>; AUnknown: TList<string>);
var
  mEntry: TSearchFile;
  mUnknown: Boolean;
  mPlace: Integer;
begin
  // Nur Dateien, die laut Wortindex einen der Aufrufe nennen können, statt jede Datei je Aufruf zu fragen.
  for mPlace in FilesNaming(TArray<string>.Create(cRegisterCalls[0], cRegisterCalls[1], cRegisterCalls[2])) do
  begin
    mEntry := FFiles[mPlace];
    if MentionsRegisterCall(mEntry.FileName, mUnknown) and not mUnknown then
    begin
      AFiles.Add(mEntry);
    end
    else if mUnknown then
    begin
      AUnknown.Add(mEntry.FileName);
    end;
  end;
end;

function TPublicMemberArea.FileRegisters(const AFile, AShort: string): Boolean;
var
  mText: string;
  mTree: TSyntaxTree;
begin
  if not ReadText(AFile, mText) then
  begin
    Exit(True);
  end;
  mTree := TSyntaxTreeCache.Parse(mText);
  try
    Result := RegistersIn(mTree.Tokens, AShort);
  finally
    mTree.Free;
  end;
end;

function TPublicMemberArea.Registers(const AShort, AOwnFile: string): Boolean;
var
  mEntry: TSearchFile;
  mFile: string;
begin
  if FRegisterFiles = nil then
  begin
    FindRegisterFiles;
  end;
  for mFile in FRegisterUnknown do
  begin
    if not TPathKeys.Same(mFile, AOwnFile) then
    begin
      Exit(True);
    end;
  end;
  for mEntry in FRegisterFiles do
  begin
    if not TPathKeys.Same(mEntry.FileName, AOwnFile) and FileRegisters(mEntry.FileName, AShort) then
    begin
      Exit(True);
    end;
  end;
  Result := False;
end;

end.
