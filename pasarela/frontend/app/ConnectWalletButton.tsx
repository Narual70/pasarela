"use client";

export default function ConnectWalletButton() {
  async function handleConnect() {
    if (typeof window !== "undefined" && window.ethereum) {
      const accounts = (await window.ethereum.request({
        method: "eth_requestAccounts",
      })) as string[];
      console.log("Cuenta conectada:", accounts[0]);
    } else {
      console.log("MetaMask no está instalado en este navegador");
    }
  }

  return (
    <button type="button" onClick={handleConnect}>
      Conectar MetaMask
    </button>
  );
}
