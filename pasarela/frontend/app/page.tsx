import ConnectWalletButton from "./ConnectWalletButton";

export default function Home() {
  return (
    <main className="flex min-h-screen flex-col items-center justify-center gap-4 p-8">
      <h1 className="text-2xl font-bold">Pasarela Token - Base Sepolia</h1>
      <ConnectWalletButton />
    </main>
  );
}
